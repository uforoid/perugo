// A Spyfall bot: joins a room (LAN or online) and plays the round so a match
// can be driven from the terminal. It never prints the secret of the phone it
// runs on unless the game is over.
//
//   dart run tool/spyfall_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/spyfall_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

/// Never call stdout.flush() inside the periodic timer: it can block the
/// event loop and stall the whole client. Only the join banner is flushed.
Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: spyfall_bot.dart lan <host> <port> <name>'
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
  var accused = false;
  var lastAction = DateTime.now();

  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final v = client.view;
    if (v == null) return;
    final pub = (v['public'] as Map?)?.cast<String, dynamic>() ?? const {};
    final me = (v['me'] as Map?)?.cast<String, dynamic>() ?? const {};
    final phase = '${v['phaseName'] ?? v['phase']}';
    final timeLeft = (pub['timeLeft'] as num?)?.toInt() ?? 0;
    final line = 'STATE $phase tempo=${timeLeft}s '
        'votanti=${pub['hannoVotato']}/${pub['devonoVotare']} '
        'ruolo=${me['ruolo']}';
    if (line != lastLog) {
      lastLog = line;
      stdout.writeln(line);
    }
    if (client.reconnecting) return;

    final myId = client.myId ?? '';
    final seats = (v['seats'] as List? ?? const [])
        .map((e) => '${(e as Map)['id']}')
        .toList(growable: false);
    final players = ((pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final hannoVotato = {
      for (final p in players)
        if (p['haVotato'] == true) '${p['id']}',
    };

    // In an online room the owner (first phone in) starts the match.
    final inRoom = seats.length;
    if ('${v['phase']}' == 'lobby') {
      if (client.isRoomOwner &&
          v['canStart'] == true &&
          inRoom >= ((v['minPlayers'] as num?)?.toInt() ?? 4) &&
          DateTime.now().difference(lastAction) >=
              const Duration(milliseconds: 400)) {
        client.startGame();
        lastAction = DateTime.now();
        stdout.writeln('ACTION start');
      }
      return;
    }

    if (phase == 'over') {
      // The round is decided: the host deals a rematch with deal(). The bot
      // only reports the outcome and stops acting.
      if (!printedResult) {
        printedResult = true;
        stdout.writeln('RESULT ${pub['result']}');
      }
      return;
    }

    // One action every 400 ms at most: keeps the log readable.
    if (DateTime.now().difference(lastAction) <
        const Duration(milliseconds: 400)) {
      return;
    }

    final sonoSpia = me['ruolo'] == 'spia';

    // The spy tries its luck once the clock is running low.
    if (sonoSpia && me['puoIndovinare'] == true && timeLeft <= 60) {
      final luoghi = ((me['luoghi'] as List?) ?? const [])
          .map((e) => '$e')
          .toList(growable: false);
      if (luoghi.isNotEmpty) {
        final scelta = luoghi[myId.hashCode.abs() % luoghi.length];
        client.intent('indovina', {'luogo': scelta});
        lastAction = DateTime.now();
        stdout.writeln('ACTION indovina $scelta');
        return;
      }
    }

    if (phase == 'turno' && me['puoAccusare'] == true && !accused) {
      // The bot accuses when the clock is nearly up, otherwise it keeps
      // talking (the app has no chat, so it simply waits).
      if (timeLeft <= 45) {
        accused = true;
        client.intent('accusa');
        lastAction = DateTime.now();
        stdout.writeln('ACTION accusa');
      }
      return;
    }

    if (phase == 'voto' && me['puoVotare'] == true) {
      final candidati = [
        for (final id in seats)
          if (id != myId && !hannoVotato.contains(id)) id,
      ];
      // Fall back to "nessuno" when nobody looks more suspicious than another.
      final bersaglio =
          candidati.isEmpty ? 'nessuno' : candidati[myId.hashCode.abs() % candidati.length];
      client.intent('voto', {'bersaglio': bersaglio});
      lastAction = DateTime.now();
      stdout.writeln('ACTION voto $bersaglio');
      return;
    }
  });
}
