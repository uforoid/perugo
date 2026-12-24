// A Love Letter bot: joins a room (LAN or online) and plays legal moves so a
// match can be driven from the terminal.
//
//   dart run tool/loveletter_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/loveletter_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

/// Cards it is happy to play, best first: the princess stays in hand as long
/// as possible because discarding her costs the round.
const List<String> _ordineCarte = [
  'guardia',
  'barone',
  'sacerdote',
  'principe',
  're',
  'ancella',
  'contessa',
  'principessa',
];

/// Cards it likes to name with a Guardia: the strong ones people keep.
const List<String> _ordineNomi = [
  'principessa',
  'contessa',
  're',
  'principe',
  'ancella',
  'barone',
  'sacerdote',
];

Map<String, dynamic>? _scegli(
    List<Map<String, dynamic>> mosse, List<String> miaMano, String myId) {
  Map<String, dynamic>? best;
  var bestScore = -999;
  for (final m in mosse) {
    final carta = '${m['carta']}';
    var score = 100 -
        10 *
            (_ordineCarte.indexOf(carta) < 0
                ? _ordineCarte.length
                : _ordineCarte.indexOf(carta));
    final nome = m['nome'] == null ? null : '${m['nome']}';
    if (nome != null) {
      final i = _ordineNomi.indexOf(nome);
      score += i < 0 ? 0 : 7 - i;
      // mai nominare una carta che ho già in mano
      if (miaMano.contains(nome)) score -= 4;
    }
    // preferisce colpire gli altri piuttosto che se stesso
    if ('${m['bersaglio']}' == myId) score -= 6;
    if (score > bestScore) {
      bestScore = score;
      best = m;
    }
  }
  return best;
}

Future<void> main(List<String> args) async {
  if (args.length < 4) {
    stderr.writeln('uso: loveletter_bot.dart lan <host> <port> <name>'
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
  var printedResult = false;
  var lastAction = DateTime.now();
  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final v = client.view;
    if (v == null) return;
    final pub = (v['public'] as Map?)?.cast<String, dynamic>() ?? const {};
    final me = (v['me'] as Map?)?.cast<String, dynamic>() ?? const {};
    final phase = '${v['phaseName'] ?? v['phase']}';
    final turn = pub['turn'];
    final line = 'STATE $phase round=${pub['round']} turn=$turn '
        'mazzo=${pub['deckCount']} scarti=${(pub['scarti'] as List?)?.length ?? 0}';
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

    if (phase == 'turn' && turn == client.myId) {
      final myId = client.myId ?? '';
      final mano = ((me['mano'] as List?) ?? const [])
          .map((e) => '${(e as Map)['carta']}')
          .toList();
      final mosse = ((me['giocate'] as List?) ?? const [])
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      final mossa = _scegli(mosse, mano, myId);
      if (mossa == null) return;
      client.intent('gioca', mossa);
      lastAction = DateTime.now();
      final nome = mossa['nome'] == null ? '' : ' nominando ${mossa['nome']}';
      final bersaglio =
          mossa['bersaglio'] == null ? '' : ' su ${mossa['bersaglio']}';
      stdout.writeln('ACTION gioca ${mossa['carta']}$bersaglio$nome');
      return;
    }

    if (phase == 'roundOver') {
      client.intent('next');
      lastAction = DateTime.now();
      stdout.writeln('ACTION next');
      return;
    }

    if (phase == 'over' && !printedResult) {
      printedResult = true;
      stdout.writeln('RESULT ${pub['result']}');
    }
  });
}
