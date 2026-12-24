// Un bot di Secret Hitler: entra in una stanza (LAN o online) e gioca mosse
// legali, così una partita si può portare avanti dal terminale.
//
//   dart run tool/secret_hitler_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/secret_hitler_bot.dart online KQZF Anna [baseUrl]
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

List<String> _lista(dynamic v) =>
    ((v as List?) ?? const []).map((e) => '$e').toList(growable: false);

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: secret_hitler_bot.dart lan <host> <port> <name>'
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
  var fineStampata = false;
  Timer.periodic(const Duration(milliseconds: 250), (_) {
    final v = client.view;
    if (v == null) return;
    final pub = (v['public'] as Map?)?.cast<String, dynamic>() ?? const {};
    final me = (v['me'] as Map?)?.cast<String, dynamic>() ?? const {};
    final phase = '${v['phaseName'] ?? v['phase']}';
    final mio = client.myId ?? '';
    final ruolo = '${me['ruolo'] ?? ''}';
    final mano = _lista(me['mano']);

    final line = 'STATE $phase presidente=${pub['presidente']} '
        'cancelliere=${pub['cancelliere']} '
        'liberali=${pub['liberali']} fascisti=${pub['fascisti']} '
        'mazzo=${pub['mazzo']} ruolo=$ruolo mano=$mano';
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
    if (phase == 'over' || '${v['phase']}' == 'over') {
      if (fineStampata) return;
      fineStampata = true;
      final res = (pub['result'] as Map?)?.cast<String, dynamic>();
      stdout.writeln('RESULT ${res?['vincitore']} — ${res?['motivo']}');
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
    final presidente = '${pub['presidente'] ?? ''}';
    final cancelliere = '${pub['cancelliere'] ?? ''}';
    final conosci = _lista(me['conosci']).toSet();

    switch (phase) {
      case 'elezione':
        if (presidente != mio) return;
        final candidati = _lista(pub['candidati']);
        if (candidati.isEmpty) return;
        // Come Liberale evito chi so essere Fascista; come Fascista cerco un
        // compagno (o Hitler) se posso.
        final alleati = ruolo == 'liberale'
            ? candidati.where((id) => !conosci.contains(id)).toList()
            : candidati.where((id) => conosci.contains(id)).toList();
        final scelta = alleati.isNotEmpty ? alleati.first : candidati.first;
        agisci('candidato', {'bersaglio': scelta});
        return;

      case 'voto':
        final voti = ((pub['voti'] as Map?) ?? const {}).cast<String, dynamic>();
        if (voti.containsKey(mio)) return;
        final sospetto = ruolo == 'liberale' && conosci.contains(cancelliere);
        agisci('voto', {'si': !sospetto});
        return;

      case 'legislativa':
        if (presidente != mio || mano.isEmpty) return;
        // Un Liberale scarta una fascista se può, un Fascista il contrario.
        final voglio = ruolo == 'liberale' ? 'fascista' : 'liberale';
        final scelta = mano.contains(voglio) ? voglio : mano.first;
        agisci('scarta', {'politica': scelta});
        return;

      case 'legislativa2':
        if (cancelliere != mio || mano.isEmpty) return;
        final voglio = ruolo == 'liberale' ? 'liberale' : 'fascista';
        final scelta = mano.contains(voglio) ? voglio : mano.first;
        agisci('promulga', {'politica': scelta});
        return;

      case 'potere':
        if (presidente != mio) return;
        final potere = '${pub['potere'] ?? ''}';
        if (potere != 'indaga' && potere != 'esecuzione') return;
        // Bersaglio: un compagno non si tocca, il resto va bene.
        final List<String> candidati = vivi
            .where((id) =>
                id != mio && !(ruolo != 'liberale' && conosci.contains(id)))
            .toList(growable: false);
        final List<String> altro = candidati.isNotEmpty
            ? candidati
            : vivi.where((id) => id != mio).toList(growable: false);
        if (altro.isEmpty) return;
        agisci(potere, {'bersaglio': altro.first});
        return;

      default:
        return;
    }
  });
}
