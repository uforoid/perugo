// Un bot di Avalon: entra in una stanza (LAN o online) e gioca mosse legali,
// così una partita si può portare avanti dal terminale.
//
//   dart run tool/avalon_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/avalon_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

const Set<String> _malvagi = {'assassino', 'morgana', 'mordred', 'oberon'};

List<String> _lista(dynamic v) =>
    ((v as List?) ?? const []).map((e) => '$e').toList(growable: false);

int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: avalon_bot.dart lan <host> <port> <name>'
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
    final mio = client.myId ?? '';
    final ruolo = '${me['ruolo'] ?? ''}';
    final squadra = _lista(pub['squadra']);
    final voti = ((pub['voti'] as Map?) ?? const {}).cast<String, dynamic>();

    final line = 'STATE $phase missione=${pub['missione']} '
        'capo=${pub['capo']} rifiuti=${pub['rifiuti']} '
        'squadra=$squadra ruolo=$ruolo assente=${voti.containsKey(mio) ? 'si' : 'no'}';
    if (line != lastLog) {
      lastLog = line;
      stdout.writeln(line);
    }
    if (client.reconnecting) return;

    // In una stanza online il proprietario (il primo telefono entrato) avvia
    // la partita.
    final seduti = ((v['seats'] as List?) ?? const []).length;
    if ('${v['phase']}' == 'lobby' &&
        client.isRoomOwner &&
        (v['canStart'] == true) &&
        seduti >= ((v['minPlayers'] as num?)?.toInt() ?? 5)) {
      if (DateTime.now().difference(lastAction) >=
          const Duration(milliseconds: 400)) {
        client.startGame();
        lastAction = DateTime.now();
        stdout.writeln('ACTION start');
      }
      return;
    }

    // Una mossa ogni 400 ms al massimo: il registro resta leggibile.
    if (DateTime.now().difference(lastAction) <
        const Duration(milliseconds: 400)) {
      return;
    }
    if (phase == 'over') {
      final res = (pub['result'] as Map?)?.cast<String, dynamic>();
      if (res != null) stdout.writeln('RESULT ${res['vincitore']} — ${res['motivo']}');
      return;
    }

    void agisci(String nome, [Map<String, dynamic>? a]) {
      client.intent(nome, a);
      stdout.writeln('ACTION $nome ${a ?? ''}');
      lastAction = DateTime.now();
    }

    final players = ((pub['players'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
    final vivi = players
        .where((p) => p['out'] != true)
        .map((p) => '${p['id']}')
        .toList(growable: false);

    if (phase == 'proposta') {
      if (pub['capo'] != mio) return;
      final dimensione = _n(pub['dimensione']);
      // Metto me stesso e poi i primi altri: mossa sempre legale.
      final ids = <String>[
        mio,
        ...vivi.where((id) => id != mio),
      ].take(dimensione).toList(growable: false);
      agisci('proposta', {'squadra': ids});
      return;
    }

    if (phase == 'voto') {
      if (voti.containsKey(mio)) return;
      // Con 4 rifiuti il prossimo no consegna la vittoria ai Malvagi.
      final pericolo = _n(pub['rifiuti']) >= 4;
      // Voto sì se la squadra contiene me o se non contiene malvagi noti.
      final complici = _lista(me['complici']);
      final infetta = squadra.any((id) => complici.contains(id));
      agisci('voto', {'si': pericolo || !infetta});
      return;
    }

    if (phase == 'missione') {
      if (!squadra.contains(mio)) return;
      // I buoni non possono far fallire: mandano sempre "riuscita".
      // Un malvagio fa fallire la missione, tranne se è già in vantaggio.
      final fallisci = _malvagi.contains(ruolo);
      agisci('missione', {'fallisci': fallisci});
      return;
    }

    if (phase == 'assassino') {
      if (ruolo != 'assassino') return;
      // Colpisce il primo giocatore che non sia un complice noto: di solito
      // è Merlino (o qualcuno che si comporta come tale).
      final complici = _lista(me['complici']);
      final candidati = vivi
          .where((id) => id != mio && !complici.contains(id))
          .toList(growable: false);
      if (candidati.isEmpty) return;
      agisci('assassina', {'bersaglio': candidati.first});
      return;
    }
  });
}
