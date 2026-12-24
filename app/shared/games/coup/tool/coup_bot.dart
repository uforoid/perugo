// Un bot di Coup: entra in una stanza (LAN o online) e gioca mosse legali, così
// una partita si può portare avanti dal terminale.
//
//   dart run tool/coup_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/coup_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: coup_bot.dart lan <host> <port> <name>'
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

  var lastLog = '';
  var lastAction = DateTime.now();
  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final v = client.view;
    if (v == null) return;
    final pub = (v['public'] as Map?)?.cast<String, dynamic>() ?? const {};
    final me = (v['me'] as Map?)?.cast<String, dynamic>() ?? const {};
    final phase = '${v['phaseName'] ?? v['phase']}';
    final waiting = pub['waiting'];
    final azione = (pub['azione'] as Map?)?.cast<String, dynamic>();
    final line = 'STATE $phase waiting=$waiting turn=${pub['turn']} '
        'azione=${azione?['tipo']} monete=${me['monete']} '
        'carte=${(me['carte'] as List?)?.length ?? 0}';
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

    // Una mossa ogni 400 ms al massimo: il registro resta leggibile.
    if (DateTime.now().difference(lastAction) <
        const Duration(milliseconds: 400)) {
      return;
    }
    if (phase == 'over') return;

    final mio = client.myId;
    final carte = ((me['carte'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
    final ruoli = carte.map((c) => '${c['role']}').toList();
    final monete = (me['monete'] as num?)?.toInt() ?? 0;
    final players = ((pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList();
    final avversari = players
        .where((p) =>
            p['id'] != mio && p['out'] != true && (p['cards'] as int? ?? 0) > 0)
        .toList();

    void agisci(String nome, [Map<String, dynamic>? a]) {
      client.intent(nome, a);
      stdout.writeln('ACTION $nome ${a ?? ''}');
      lastAction = DateTime.now();
    }

    if (waiting != mio) return;

    if (phase == 'turn') {
      if (avversari.isEmpty) return;
      final tgt = '${avversari.first['id']}';
      if (monete >= 7) {
        agisci('azione', {'tipo': 'colpo', 'bersaglio': tgt});
      } else if (monete >= 3 && ruoli.contains('killer')) {
        agisci('azione', {'tipo': 'assassinio', 'bersaglio': tgt});
      } else if (ruoli.contains('duca')) {
        agisci('azione', {'tipo': 'tassa'});
      } else {
        agisci('azione', {'tipo': 'reddito'});
      }
      return;
    }

    if (phase == 'sfida' || phase == 'sfidaBlocco') {
      agisci('passa');
      return;
    }

    if (phase == 'blocco') {
      // Blocca solo se il bersaglio sono io e ho davvero il ruolo.
      final tipo = '${azione?['tipo']}';
      final bersaglio = azione?['bersaglio'] == mio;
      if (bersaglio && tipo == 'aiuto' && ruoli.contains('duca')) {
        agisci('blocca', {'ruolo': 'duca'});
      } else if (bersaglio &&
          tipo == 'assassinio' &&
          ruoli.contains('contessa')) {
        agisci('blocca', {'ruolo': 'contessa'});
      } else if (bersaglio && tipo == 'ruba' && ruoli.contains('capitano')) {
        agisci('blocca', {'ruolo': 'capitano'});
      } else if (bersaglio &&
          tipo == 'ruba' &&
          ruoli.contains('ambasciatore')) {
        agisci('blocca', {'ruolo': 'ambasciatore'});
      } else {
        agisci('passa');
      }
      return;
    }

    if (phase == 'perdi') {
      if (carte.isEmpty) return;
      agisci('perdi', {'carta': 0});
      return;
    }

    if (phase == 'scambio') {
      // Tiene le carte che ha già: mossa sempre legale.
      agisci('tieni', {
        'carte': [for (final c in carte) '${c['id']}'],
      });
      return;
    }

    if (phase == 'over') {
      stdout.writeln('RESULT ${pub['result']}');
    }
  });
}
