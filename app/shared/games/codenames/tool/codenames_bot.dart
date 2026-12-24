// Un bot di Codenames: entra in una stanza (LAN o online) e gioca mosse
// legali, così una partita si può portare avanti dal terminale.
//
//   dart run tool/codenames_bot.dart lan 127.0.0.1 47841 Anna
//   dart run tool/codenames_bot.dart online KQZF Anna [baseUrl]
//
// Il bot usa solo la propria vista: come capitano guarda la chiave e chiama le
// proprie carte, come agente tocca una carta coperta a caso fra quelle rimaste.
import 'dart:async';
import 'dart:io';

import 'package:party_net/party_net.dart';

/// Parole d'indizio generiche: si sceglie la prima che non sia già in griglia.
const List<String> _indizi = [
  'animale',
  'colore',
  'cibo',
  'viaggio',
  'natura',
  'guerra',
  'tempo',
  'lavoro',
  'sport',
  'vacanza',
  'orchestra',
  'vecchio',
];

int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

List<Map<String, dynamic>> _mappe(dynamic v) => ((v as List?) ?? const [])
    .map((e) => (e as Map).cast<String, dynamic>())
    .toList(growable: false);

List<String> _lista(dynamic v) =>
    ((v as List?) ?? const []).map((e) => '$e').toList(growable: false);

Map<String, dynamic> _mappa(dynamic v) =>
    ((v as Map?) ?? const {}).cast<String, dynamic>();

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('uso: codenames_bot.dart lan <host> <port> <name>'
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
    final pub = _mappa(v['public']);
    final me = _mappa(v['me']);
    final phase = '${v['phaseName'] ?? v['phase']}';
    final squadra = '${me['squadra'] ?? ''}';
    final ruolo = '${me['ruolo'] ?? ''}';
    final attiva = '${pub['squadraAttiva'] ?? ''}';
    final griglia = _mappe(pub['griglia']);
    final chiave = _lista(me['chiave']);

    final line = 'STATE $phase squadra=$squadra ruolo=$ruolo attiva=$attiva '
        'tentativi=${_n(pub['tentativiRimasti'])} '
        'rimaste=${pub['rimaste']} indizio=${pub['indizio']}';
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
        seduti >= ((v['minPlayers'] as num?)?.toInt() ?? 4)) {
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
      final res = _mappa(pub['result']);
      if (res.isNotEmpty) {
        stdout.writeln('RESULT ${res['vincitore']} — ${res['motivo']}');
      }
      return;
    }

    void agisci(String nome, [Map<String, dynamic>? a]) {
      client.intent(nome, a);
      stdout.writeln('ACTION $nome ${a ?? ''}');
      lastAction = DateTime.now();
    }

    // Il mio turno per indovinare: tocca una carta coperta.
    bool coperta(int i) => griglia[i]['scoperta'] != true;

    if (phase == 'indovinare' && squadra == attiva) {
      // Da capitano scelgo una mia carta; da agente non vedo la chiave, quindi
      // provo la prima carta coperta.
      var scelta = -1;
      if (ruolo == 'capitano' && chiave.length == griglia.length) {
        for (var i = 0; i < griglia.length; i++) {
          if (chiave[i] == squadra && coperta(i)) {
            scelta = i;
            break;
          }
        }
      }
      if (scelta < 0) {
        for (var i = 0; i < griglia.length; i++) {
          if (coperta(i)) {
            scelta = i;
            break;
          }
        }
      }
      if (scelta >= 0) agisci('scegli', {'indice': scelta});
      return;
    }

    // Il mio turno per l'indizio: solo il capitano della squadra di turno.
    if (phase == 'turno' && ruolo == 'capitano' && squadra == attiva) {
      final inGriglia =
          griglia.map((e) => '${e['parola']}').toSet();
      final parola = _indizi.firstWhere((p) => !inGriglia.contains(p),
          orElse: () => 'parola');
      var quante = 1;
      if (chiave.length == griglia.length) {
        var mie = 0;
        for (var i = 0; i < griglia.length; i++) {
          if (chiave[i] == squadra && coperta(i)) mie++;
        }
        if (mie > 1) quante = mie > 3 ? 3 : mie;
      }
      agisci('indizio', {'parola': parola, 'numero': quante});
      return;
    }
  });
}
