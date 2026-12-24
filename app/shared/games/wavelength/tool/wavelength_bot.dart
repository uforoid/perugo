// A Wavelength bot: joins a room (LAN or online) and plays legal moves so a
// match can be driven from the terminal. It only uses what its own phone may
// see: the spectrum card, the clue and — when it is the psychic — the wedge.
//
//   dart run tool/wavelength_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/wavelength_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

Map<String, dynamic> _map(dynamic raw) =>
    raw is Map ? raw.cast<String, dynamic>() : const <String, dynamic>{};

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: wavelength_bot.dart lan <host> <port> <name>'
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
  var lastResult = '';
  var lastAction = DateTime.now();

  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final v = client.view;
    if (v == null) return;
    final pub = _map(v['public']);
    final me = _map(v['me']);
    final phase = '${v['phaseName'] ?? v['phase']}';
    final line = 'STATE $phase round=${pub['round']} '
        'punti=${pub['punteggio']}/${pub['obiettivo']} '
        'indovino=${pub['indovino']} stime=${pub['stimeRicevute']}/'
        '${pub['stimeAttese']}';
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
        played >= ((v['minPlayers'] as num?)?.toInt() ?? 3)) {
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

    final carta = _map(pub['carta']);
    final sinistra = '${carta['sinistra'] ?? ''}';
    final destra = '${carta['destra'] ?? ''}';

    // 1. Clue: only the psychic, and only in the 'indizio' phase. The bot reads
    //    its own private wedge and turns it into a hint everybody can use.
    if (phase == 'indizio' && me['possoIndiziare'] == true) {
      final target = (me['bersaglio'] as num?)?.toInt() ?? 50;
      String testo;
      if (target < 30) {
        testo = 'Estremo verso $sinistra';
      } else if (target < 45) {
        testo = 'Verso $sinistra';
      } else if (target > 70) {
        testo = 'Estremo verso $destra';
      } else if (target > 55) {
        testo = 'Verso $destra';
      } else {
        testo = 'A metà strada';
      }
      if (testo.length > 60) testo = testo.substring(0, 60);
      client.intent('indizio', {'testo': testo});
      stdout.writeln('ACTION indizio "$testo" (bersaglio $target)');
      lastAction = DateTime.now();
      return;
    }

    // 2. Estimate: every player but the psychic, once per round.
    if (phase == 'stima' && me['possoStimare'] == true) {
      final indizio = '${pub['indizio'] ?? ''}';
      int valore;
      if (indizio.startsWith('Estremo verso $sinistra')) {
        valore = 15;
      } else if (indizio.startsWith('Estremo verso $destra')) {
        valore = 85;
      } else if (indizio.startsWith('Verso $sinistra')) {
        valore = 32;
      } else if (indizio.startsWith('Verso $destra')) {
        valore = 68;
      } else {
        valore = 50;
      }
      client.intent('stima', {'valore': valore});
      stdout.writeln('ACTION stima $valore');
      lastAction = DateTime.now();
      return;
    }

    // 3. Round resolved: anybody may ask for the next one.
    if (phase == 'risultato') {
      final dial = pub['media'];
      final bersaglio = pub['bersaglio'];
      stdout.writeln('ROUND ${pub['round']} lancetta=$dial '
          'bersaglio=$bersaglio punti=${pub['lastResult']?['punti']}');
      client.intent('prossimo');
      stdout.writeln('ACTION prossimo');
      lastAction = DateTime.now();
      return;
    }

    // 4. Match over: nothing to do, the log already shows the result.
    if (phase == 'over') {
      final res = _map(pub['result']);
      final resLine = 'RESULT punti=${res['punteggio']}/${res['obiettivo']} '
          'vittoria=${res['vittoria']} round=${res['round']}';
      if (resLine != lastResult) {
        lastResult = resLine;
        stdout.writeln(resLine);
      }
    }
  });
}
