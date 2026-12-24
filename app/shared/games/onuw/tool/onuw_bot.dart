// Un bot per One Night Ultimate Werewolf: entra in una stanza (LAN o online) e
// gioca mosse legali, così una partita si può pilotare dal terminale.
//
//   dart run tool/onuw_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/onuw_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:party_net/party_net.dart';

Future<void> main(List<String> args) async {
  if (args.length < 4) {
    stderr.writeln('uso: onuw_bot.dart lan <host> <port> <name>'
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
    final base = args.length > 4 ? args[4] : kPartyServerBaseUrl;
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

  final rng = Random();
  var lastLog = '';
  var lastAction = DateTime.now();
  var chiestoVoto = false;
  var guardato = 0;

  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final v = client.view;
    if (v == null) return;
    final pub = (v['public'] as Map?)?.cast<String, dynamic>() ?? const {};
    final me = (v['me'] as Map?)?.cast<String, dynamic>() ?? const {};
    final phase = '${v['phaseName'] ?? v['phase']}';
    final sub = '${pub['sub'] ?? ''}';
    final passo = '${pub['passo'] ?? ''}';
    final seats = ((v['seats'] as List?) ?? const [])
        .map((e) => '${(e as Map)['id']}')
        .toList(growable: false);

    final line = 'STATE $phase passo=$passo '
        '(${pub['passoNumero']}/${pub['passiTotale']}) '
        'ruolo=${me['ruolo']} tocca=${me['tocca']} '
        'attesa=${pub['inAttesa']} tempo=${pub['tempo']}';
    if (line != lastLog) {
      lastLog = line;
      stdout.writeln(line);
    }
    if (client.reconnecting) return;

    // In una stanza online il proprietario (il primo telefono) avvia la partita.
    final giocatori = ((v['seats'] as List?) ?? const []).length;
    if ('${v['phase']}' == 'lobby' &&
        client.isRoomOwner &&
        (v['canStart'] == true) &&
        giocatori >= ((v['minPlayers'] as num?)?.toInt() ?? 3)) {
      if (DateTime.now().difference(lastAction) >=
          const Duration(milliseconds: 400)) {
        client.startGame();
        lastAction = DateTime.now();
        stdout.writeln('ACTION start');
      }
      return;
    }

    // Una azione ogni 400 ms al massimo: il registro resta leggibile.
    if (DateTime.now().difference(lastAction) <
        const Duration(milliseconds: 400)) {
      return;
    }

    void agisci(String nome, [Map<String, dynamic>? a]) {
      client.intent(nome, a);
      lastAction = DateTime.now();
      stdout.writeln('ACTION $nome ${a ?? ''}'.trim());
    }

    final altri = seats.where((id) => id != client.myId).toList();

    // ------------------------------------------------------------- notte ---
    if (sub == 'notte') {
      if (me['tocca'] != true) return;
      if (passo == 'lupi') {
        agisci('fatto');
        return;
      }
      if (me['agito'] != true) {
        switch (passo) {
          case 'veggente':
            guardato++;
            if (guardato.isEven || altri.isEmpty) {
              agisci('guarda', {'centro': true});
            } else {
              agisci('guarda', {'bersaglio': _aCaso(altri, rng)});
            }
            break;
          case 'ladro':
            if (altri.isNotEmpty) {
              agisci('scambia', {'bersaglio': _aCaso(altri, rng)});
            }
            break;
          case 'disturbatore':
            if (altri.length >= 2) {
              final scelti = altri.toList()..shuffle(rng);
              agisci('scambia', {'a': scelti[0], 'b': scelti[1]});
            }
            break;
          case 'ubriaco':
            agisci('scambia', {'centro': true});
            break;
        }
        return;
      }
      agisci('fatto');
      return;
    }

    // ------------------------------------------------------------ giorno ---
    if (sub == 'giorno') {
      if (!chiestoVoto) {
        chiestoVoto = true;
        agisci('vota_ora');
      }
      return;
    }

    // -------------------------------------------------------------- voto ---
    if (sub == 'voto') {
      chiestoVoto = false;
      if (me['mioVoto'] != null) return;
      if (seats.isEmpty) return;
      agisci('voto', {'bersaglio': _aCaso(seats, rng)});
      return;
    }

    if (sub == 'over' || phase == 'over') return;
  });
}

String _aCaso(List<String> ids, Random rng) => ids[rng.nextInt(ids.length)];
