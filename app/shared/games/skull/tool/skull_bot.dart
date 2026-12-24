// A Skull bot: joins a room (LAN or online) and plays legal moves so a match
// can be driven from the terminal.
//
//   dart run tool/skull_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/skull_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: skull_bot.dart lan <host> <port> <name>'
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
    final pub = (v['public'] as Map?)?.cast<String, dynamic>() ?? const {};
    final me = (v['me'] as Map?)?.cast<String, dynamic>() ?? const {};
    final phase = '${v['phaseName'] ?? v['phase']}';
    final turn = pub['turn'];
    final line = 'STATE $phase round=${pub['round']} bid=${pub['bid']} '
        'bidder=${pub['bidder']} table=${pub['tableCount']} turn=$turn';
    if (line != lastLog) {
      lastLog = line;
      stdout.writeln(line);
    }
    if (client.reconnecting) return;
    // In an online room the owner (first phone in) starts the match.
    final played = ((v['seats'] as List?) ?? const []).length;
    if ('${v['phase']}' == 'lobby' &&
        client.isRoomOwner &&
        (v['canStart'] == true) &&
        played >= ((v['minPlayers'] as num?)?.toInt() ?? 2)) {
      if (DateTime.now().difference(lastAction) >=
          const Duration(milliseconds: 400)) {
        client.startGame();
        lastAction = DateTime.now();
        stdout.writeln('ACTION start');
      }
      return;
    }
    // One action every 400 ms at most: keeps the log readable.
    if (DateTime.now().difference(lastAction) <
        const Duration(milliseconds: 400)) {
      return;
    }
    final discs = ((me['discs'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
    final inHand = discs.where((d) => d['onTable'] != true).toList();
    final onTable = discs.where((d) => d['onTable'] == true).toList();
    final pile = ((pub['pile'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
    final tableCount = (pub['tableCount'] as num?)?.toInt() ?? 0;
    final bid = (pub['bid'] as num?)?.toInt() ?? 0;

    if ((phase == 'placing' || phase == 'bidding') && turn == client.myId) {
      if (phase == 'bidding') {
        client.intent('pass');
        lastAction = DateTime.now();
        stdout.writeln('ACTION pass');
        return;
      }
      final flowers = inHand.where((d) => d['face'] == 'flower').toList();
      if (flowers.isNotEmpty) {
        client.intent('place', {'id': flowers.first['id']});
        stdout.writeln('ACTION place ${flowers.first['id']}');
      } else if (onTable.isNotEmpty && bid + 1 <= tableCount) {
        client.intent('bid', {'qty': bid + 1});
        stdout.writeln('ACTION bid ${bid + 1}');
      }
      lastAction = DateTime.now();
      return;
    }

    if (phase == 'flipping' && pub['bidder'] == client.myId) {
      final mine = pile
          .where((d) => d['owner'] == client.myId && d['revealed'] != true)
          .toList();
      final any = pile.where((d) => d['revealed'] != true).toList();
      final target =
          mine.isNotEmpty ? mine.first : (any.isNotEmpty ? any.first : null);
      if (target != null) {
        client.intent('flip', {'id': target['id']});
        stdout.writeln('ACTION flip ${target['id']}');
        lastAction = DateTime.now();
      }
      return;
    }

    if (phase == 'discarding' && pub['bidder'] == client.myId) {
      final flowers = discs.where((d) => d['face'] == 'flower').toList();
      final target = flowers.isNotEmpty
          ? flowers.first
          : (discs.isEmpty ? null : discs.first);
      if (target != null) {
        client.intent('discard', {'id': target['id']});
        stdout.writeln('ACTION discard ${target['id']}');
        lastAction = DateTime.now();
      }
      return;
    }

    if (phase == 'roundOver') {
      client.intent('next');
      stdout.writeln('ACTION next');
      lastAction = DateTime.now();
      return;
    }
  });
}
