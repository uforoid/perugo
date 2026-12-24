// A Hanabi bot: joins a room (LAN or online) and plays legal moves so a match
// can be driven from the terminal. It only uses what its own phone may see:
// the other players' hands and the public clue marks on its own cards.
//
//   dart run tool/hanabi_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/hanabi_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

Map<String, dynamic> _map(dynamic raw) =>
    raw is Map ? raw.cast<String, dynamic>() : const <String, dynamic>{};

List<Map<String, dynamic>> _list(dynamic raw) => raw is List
    ? raw.map((e) => _map(e)).toList(growable: false)
    : const <Map<String, dynamic>>[];

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: hanabi_bot.dart lan <host> <port> <name>'
        ' | online <code> <name> [baseUrl]');
    exit(2);
  }
  final mode = args[0];
  final client = PartyClient();
  String? err;
  if (mode == 'lan') {
    err = await client.connectLan(args[1],
        port: int.parse(args[2]), name: args[3]);
  } else {
    final base = args.length > 3 ? args[3] : kPartyServerBaseUrl;
    err =
        await client.connectOnline(baseUrl: base, name: args[2], code: args[1]);
  }
  if (err != null) {
    stderr.writeln('JOIN FAILED: $err');
    exit(1);
  }
  stdout.writeln('JOINED as ${client.myId} '
      '(${client.seats.map((s) => s['name']).join(", ")})');
  stdout.flush();

  var lastLog = '';
  var lastAction = DateTime.now();

  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final v = client.view;
    if (v == null) return;
    final pub = _map(v['public']);
    final me = _map(v['me']);
    final phase = '${v['phaseName'] ?? v['phase']}';
    final turn = pub['turn'];
    final line = 'STATE $phase deck=${pub['deck']} info=${pub['info']} '
        'strikes=${pub['strikes']} score=${pub['score']} turn=$turn';
    if (line != lastLog) {
      lastLog = line;
      stdout.writeln(line);
    }
    if (client.reconnecting) return;

    // Online rooms have no host phone: the room owner starts the match.
    if (phase == 'lobby' &&
        client.isRoomOwner &&
        v['canStart'] == true &&
        DateTime.now().difference(lastAction) >=
            const Duration(milliseconds: 400)) {
      client.startGame();
      lastAction = DateTime.now();
      stdout.writeln('ACTION start');
      return;
    }

    // One action every 400 ms at most: keeps the log readable.
    if (DateTime.now().difference(lastAction) <
        const Duration(milliseconds: 400)) {
      return;
    }
    if (phase != 'turn' || turn != client.myId) return;

    final played = _map(pub['played']);
    final marks = _map(pub['marks']);
    final info = (pub['info'] as num?)?.toInt() ?? 0;
    final hands = _map(me['hands']);
    final mine = _list(me['mine']).map((c) => '${c['id']}').toList();

    int now(String suit) => (played[suit] as num?)?.toInt() ?? 0;

    // 1. A card somebody else holds that can be laid down right now: tell them
    //    about it, with the clue they do not have yet.
    if (info > 0) {
      for (final entry in hands.entries) {
        final target = entry.key;
        for (final card in _list(entry.value)) {
          final suit = '${card['suit']}';
          final value = (card['value'] as num?)?.toInt() ?? 0;
          if (value != now(suit) + 1) continue;
          final mark = _map(marks['${card['id']}']);
          if (mark['numero'] == value && mark['colore'] == suit) continue;
          final useNumber = mark['numero'] != value;
          client.intent('indizio', {
            'bersaglio': target,
            'tipo': useNumber ? 'numero' : 'colore',
            'valore': useNumber ? value : suit,
          });
          stdout.writeln('ACTION indizio ${useNumber ? value : suit} -> '
              '${card['id']} (di $target)');
          lastAction = DateTime.now();
          return;
        }
      }
    }

    // 2. A card of my own that the marks prove playable.
    for (final id in mine) {
      final mark = _map(marks[id]);
      final suit = '${mark['colore']}';
      final value = (mark['numero'] as num?)?.toInt();
      if (mark['colore'] == null || value == null) continue;
      if (value != now(suit) + 1) continue;
      client.intent('gioca', {'carta': id});
      stdout.writeln('ACTION gioca $id (da indizio: $value $suit)');
      lastAction = DateTime.now();
      return;
    }

    // 3. Otherwise throw away a card nobody told me about: no information lost,
    //    and it buys an info token back.
    String? pick;
    for (final id in mine) {
      if (_map(marks[id]).isEmpty) {
        pick = id;
        break;
      }
    }
    pick ??= mine.isEmpty ? null : mine.first;
    if (pick != null) {
      client.intent('scarta', {'carta': pick});
      stdout.writeln('ACTION scarta $pick');
      lastAction = DateTime.now();
    }
  });
}
