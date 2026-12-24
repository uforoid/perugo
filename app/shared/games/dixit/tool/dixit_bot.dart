// A Dixit bot: joins a room (LAN or online) and plays legal moves so a match
// can be driven from the terminal.
//
//   dart run tool/dixit_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/dixit_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:party_net/party_net.dart';

/// Clues the bot uses when it is the storyteller. Plain, never a giveaway.
const List<String> _indizi = [
  'Un posto che conosco',
  'Solo io lo so',
  'Silenzio',
  'Rosso',
  'Aspettando',
  'La fine dell\'estate',
  'Non torna più',
  'Dentro',
  'Il primo giorno',
  'Troppo tardi',
];

int _listaRandom = Random().nextInt(1 << 30);

/// Card ids of my hand.
List<int> _mano(Map<String, dynamic> me) => ((me['mano'] as List?) ?? const [])
    .map((e) => e is num ? e.toInt() : int.tryParse('$e') ?? -1)
    .where((e) => e >= 0)
    .toList(growable: false);

int? _cartaDi(dynamic v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

Future<void> main(List<String> args) async {
  if (args.length < 4) {
    stderr.writeln('uso: dixit_bot.dart lan <host> <port> <name>'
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
    final narratore = pub['narratore'];
    final line = 'STATE $phase round=${pub['round']} '
        'narratore=$narratore tavolo=${(pub['tavolo'] as List?)?.length ?? 0} '
        'mazzo=${pub['deckCount']}';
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

    final myId = client.myId ?? '';
    final sonoNarratore = narratore == myId;
    final mano = _mano(me);
    _listaRandom = (_listaRandom + 7) % 100003;

    if (phase == 'racconto' && me['puoiRaccontare'] == true && mano.isNotEmpty) {
      final carta = mano[_listaRandom % mano.length];
      final testo = _indizi[(_listaRandom ~/ 7) % _indizi.length];
      client.intent('racconto', {'carta': carta, 'testo': testo});
      lastAction = DateTime.now();
      stdout.writeln('ACTION racconto carta=$carta "$testo"');
      return;
    }

    if (phase == 'scelta' && me['puoiScegliere'] == true && mano.isNotEmpty) {
      final carta = mano[_listaRandom % mano.length];
      client.intent('scegli', {'carta': carta});
      lastAction = DateTime.now();
      stdout.writeln('ACTION scegli carta=$carta');
      return;
    }

    if (phase == 'voto' && me['puoiVotare'] == true) {
      final votabili = ((me['carteVotabili'] as List?) ?? const [])
          .map(_cartaDi)
          .where((e) => e != null)
          .cast<int>()
          .toList(growable: false);
      if (votabili.isEmpty) return;
      final carta = votabili[_listaRandom % votabili.length];
      client.intent('voto', {'carta': carta});
      lastAction = DateTime.now();
      stdout.writeln('ACTION voto carta=$carta');
      return;
    }

    // The storyteller moves on to the next round (anybody could, one is enough).
    if (phase == 'risultato' && sonoNarratore) {
      client.intent('prossimo');
      lastAction = DateTime.now();
      stdout.writeln('ACTION prossimo');
      return;
    }

    if (phase == 'over' && !printedResult) {
      printedResult = true;
      stdout.writeln('RESULT ${pub['result']}');
    }
  });
}
