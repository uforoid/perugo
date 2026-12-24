import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// Una carta ruolo: una delle due "influenze" di un giocatore.
class Carta {
  Carta({required this.id, required this.role});

  /// Identificativo opaco, unico per tutta la partita.
  final String id;

  /// 'duca' | 'killer' | 'capitano' | 'ambasciatore' | 'contessa'.
  final String role;
}

/// Nomi italiani dei ruoli (per il testo mostrato a schermo).
const Map<String, String> coupNomi = {
  'duca': 'Duca',
  'killer': 'Killer',
  'capitano': 'Capitano',
  'ambasciatore': 'Ambasciatore',
  'contessa': 'Contessa',
};

/// Una riga di descrizione per ogni ruolo, usata dalle carte in mano.
const Map<String, String> coupDescrizioni = {
  'duca': 'Tassa: +3 monete. Blocca l\'Aiuto.',
  'killer': 'Assassinio: 3 monete, -1 influenza.',
  'capitano': 'Ruba: prendi 2 monete. Blocca un furto.',
  'ambasciatore': 'Scambio: peschi 2 carte. Blocca un furto.',
  'contessa': 'Blocca l\'Assassinio.',
};

/// Nomi italiani delle azioni.
const Map<String, String> coupAzioni = {
  'reddito': 'Reddito',
  'aiuto': 'Aiuto',
  'colpo': 'Colpo di Stato',
  'tassa': 'Tassa',
  'assassinio': 'Assassinio',
  'ruba': 'Ruba',
  'scambio': 'Scambio',
};

/// Coup — bluff, influenza e monete.
///
/// Ogni giocatore ha 2 carte coperte e 2 monete. Sul suo turno dichiara una
/// azione, eventualmente reclamando un ruolo che non ha: gli altri possono
/// sfidarlo, oppure bloccare l'azione con un altro ruolo (anch'esso sfidabile).
/// Chi resta senza carte è fuori; vince l'ultimo rimasto.
class CoupGame extends PartyGame {
  CoupGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'coup', seats: seats, rng: rng);

  // -------------------------------------------------------------- costanti ---

  static const List<String> ruoli = [
    'duca',
    'killer',
    'capitano',
    'ambasciatore',
    'contessa',
  ];

  static const List<String> tipiAzione = [
    'reddito',
    'aiuto',
    'colpo',
    'tassa',
    'assassinio',
    'ruba',
    'scambio',
  ];

  /// Ruolo reclamato da ogni azione sfidabile (null = azione non sfidabile).
  static const Map<String, String> ruoloDiAzione = {
    'tassa': 'duca',
    'assassinio': 'killer',
    'ruba': 'capitano',
    'scambio': 'ambasciatore',
  };

  /// Ruoli che possono bloccare una azione (vuoto/assente = non bloccabile).
  static const Map<String, List<String>> ruoliBloccanti = {
    'aiuto': ['duca'],
    'assassinio': ['contessa'],
    'ruba': ['capitano', 'ambasciatore'],
  };

  static const List<String> azioniConBersaglio = ['colpo', 'assassinio', 'ruba'];

  static const int moneteIniziali = 2;
  static const int costoColpo = 7;
  static const int costoAssassinio = 3;
  static const int moneteObbligoColpo = 10;

  // ----------------------------------------------------------------- stato ---

  /// Sotto-fase: 'turn', 'sfida', 'blocco', 'sfidaBlocco', 'perdi', 'scambio',
  /// 'over'.
  String sub = 'turn';

  final List<Carta> deck = [];
  final Map<String, List<Carta>> mani = {};
  final Map<String, int> monete = {};
  final List<String> scarti = [];

  /// Chi deve ancora rispondere in una finestra di sfida/blocco, in ordine.
  final List<String> coda = [];

  /// Ultimi avvenimenti, in italiano, per il registro a schermo.
  final List<String> log = [];

  /// Giocatore di turno (titolare dell'azione in corso).
  String? turn;

  /// Chi deve inviare la prossima intenzione.
  String? waiting;

  /// Chi deve scegliere la carta da perdere (fase 'perdi').
  String? perdente;

  /// Cosa fare dopo la perdita di un'influenza:
  /// 'fine' | 'continua' | 'risolvi' | 'annulla'.
  String? dopo;

  /// Azione in sospeso.
  String? azione;
  String? attore;
  String? bersaglio;
  String? ruoloDichiarato;

  /// Blocco in sospeso.
  String? bloccante;
  String? ruoloBlocco;

  /// Carte pescate per lo Scambio (visibili solo all'attore).
  final List<Carta> pescate = [];

  /// Vincitore, quando la partita è finita.
  String? vincitore;

  int _seq = 0;

  @override
  String get title => 'Coup';

  @override
  int get minPlayers => 2;

  @override
  int get maxPlayers => 6;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    sub = 'turn';
    deck.clear();
    mani.clear();
    monete.clear();
    scarti.clear();
    coda.clear();
    log.clear();
    pescate.clear();
    turn = null;
    waiting = null;
    perdente = null;
    dopo = null;
    azione = null;
    attore = null;
    bersaglio = null;
    ruoloDichiarato = null;
    bloccante = null;
    ruoloBlocco = null;
    vincitore = null;
    _seq = 0;

    for (final r in ruoli) {
      for (var i = 0; i < 3; i++) {
        deck.add(Carta(id: 'c${_seq++}', role: r));
      }
    }
    deck.shuffle(rng);

    for (final s in seats) {
      s.out = false;
      s.score = 0;
      monete[s.id] = moneteIniziali;
      mani[s.id] = <Carta>[];
    }
    for (var giro = 0; giro < 2; giro++) {
      for (final s in seats) {
        final c = _pesca();
        if (c != null) mani[s.id]!.add(c);
      }
    }
    if (seats.isEmpty) return;
    turn = seats.first.id;
    waiting = turn;
    _nota('Comincia ${_nome(turn)}.');
  }

  // --------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over) return 'La partita è finita';
    switch (name) {
      case 'azione':
        return _azione(playerId, args);
      case 'sfida':
        return _sfida(playerId);
      case 'passa':
        return _passa(playerId);
      case 'blocca':
        return _blocca(playerId, args);
      case 'perdi':
        return _perdi(playerId, args['carta']);
      case 'tieni':
        return _tieni(playerId, args['carte']);
      default:
        return 'Azione sconosciuta';
    }
  }

  String? _azione(String playerId, Map<String, dynamic> args) {
    if (sub != 'turn') return 'Non è il momento di dichiarare un\'azione';
    if (playerId != turn) return 'Non è il tuo turno';
    final tipo = '${args['tipo'] ?? ''}';
    if (!tipiAzione.contains(tipo)) return 'Azione sconosciuta';

    final mie = monete[playerId] ?? 0;
    if (tipo == 'colpo' && mie < costoColpo) {
      return 'Il Colpo di Stato costa $costoColpo monete';
    }
    if (tipo == 'assassinio' && mie < costoAssassinio) {
      return 'L\'Assassinio costa $costoAssassinio monete';
    }
    if (mie >= moneteObbligoColpo && tipo != 'colpo') {
      return 'Con $moneteObbligoColpo o più monete devi fare un Colpo di Stato';
    }
    if (tipo == 'scambio' && deck.isEmpty) {
      return 'Il mazzo è vuoto: non puoi fare lo Scambio';
    }

    String? tgt;
    if (azioniConBersaglio.contains(tipo)) {
      // Never cast: a wrong-typed target must be refused, not blow up.
      final raw = args['bersaglio'];
      final scelto = raw == null ? '' : '$raw';
      if (scelto.isEmpty) return 'Scegli un bersaglio';
      if (scelto == playerId) return 'Non puoi prendere di mira te stesso';
      final s = seat(scelto);
      if (s == null) return 'Bersaglio non valido';
      if (!_vivo(scelto)) return 'Quel giocatore è già fuori';
      tgt = scelto;
    } else {
      tgt = null;
    }

    // I costi si pagano quando l'azione viene dichiarata.
    if (tipo == 'colpo') monete[playerId] = mie - costoColpo;
    if (tipo == 'assassinio') monete[playerId] = mie - costoAssassinio;

    azione = tipo;
    attore = playerId;
    bersaglio = tgt;
    ruoloDichiarato = ruoloDiAzione[tipo];
    bloccante = null;
    ruoloBlocco = null;
    coda.clear();

    final testo = StringBuffer('${_nome(playerId)}: ${_nomeAzione(tipo)}');
    if (tgt != null) testo.write(' su ${_nome(tgt)}');
    if (ruoloDichiarato != null) {
      testo.write(' (dichiara ${_nomeRuolo(ruoloDichiarato!)})');
    }
    _nota('$testo.');

    _apriSfida();
    return null;
  }

  String? _sfida(String playerId) {
    if (sub == 'sfida') {
      if (playerId != waiting) return 'Non tocca a te';
      coda.removeAt(0);
      _risolviSfida(playerId, attore!, ruoloDichiarato!, blocco: false);
      return null;
    }
    if (sub == 'sfidaBlocco') {
      if (playerId != waiting) return 'Non tocca a te';
      coda.removeAt(0);
      _risolviSfida(playerId, bloccante!, ruoloBlocco!, blocco: true);
      return null;
    }
    return 'Non c\'è nulla da sfidare';
  }

  String? _passa(String playerId) {
    if (sub != 'sfida' && sub != 'blocco' && sub != 'sfidaBlocco') {
      return 'Non c\'è nulla da passare';
    }
    if (playerId != waiting) return 'Non tocca a te';
    if (coda.isNotEmpty) coda.removeAt(0);
    _avanzaFinestra();
    return null;
  }

  String? _blocca(String playerId, Map<String, dynamic> args) {
    if (sub != 'blocco') return 'Non è il momento di bloccare';
    if (playerId != waiting) return 'Non tocca a te';
    final ruolo = '${args['ruolo'] ?? ''}';
    final ammessi = ruoliBloccanti[azione] ?? const <String>[];
    if (!ammessi.contains(ruolo)) return 'Questo ruolo non blocca l\'azione';
    bloccante = playerId;
    ruoloBlocco = ruolo;
    _nota('${_nome(playerId)} blocca dichiarando ${_nomeRuolo(ruolo)}.');
    coda
      ..clear()
      ..addAll(_ordineDopo(playerId, escludi: playerId));
    if (coda.isEmpty) {
      _annulla();
      return null;
    }
    sub = 'sfidaBlocco';
    waiting = coda.first;
    return null;
  }

  String? _perdi(String playerId, dynamic carta) {
    if (sub != 'perdi') return 'Non c\'è nulla da perdere';
    if (playerId != perdente) return 'Non tocca a te';
    final carte = mani[playerId] ?? <Carta>[];
    if (carte.isEmpty) return 'Non hai più carte';

    Carta? scelta;
    final indice = carta is int ? carta : int.tryParse('$carta');
    if (indice != null) {
      if (indice < 0 || indice >= carte.length) return 'Carta non valida';
      scelta = carte[indice];
    } else {
      for (final c in carte) {
        if (c.id == '$carta') scelta = c;
      }
    }
    if (scelta == null) return 'Carta non valida';

    carte.remove(scelta);
    scarti.add(scelta.role);
    _nota('${_nome(playerId)} scopre ${_nomeRuolo(scelta.role)}.');
    if (carte.isEmpty) {
      final s = seat(playerId);
      if (s != null) s.out = true;
      _nota('${_nome(playerId)} è fuori.');
    }
    if (_controllaVincitore()) return null;
    _dopoPerdita();
    return null;
  }

  String? _tieni(String playerId, dynamic carte) {
    if (sub != 'scambio') return 'Non è il momento dello Scambio';
    if (playerId != waiting) return 'Non tocca a te';
    if (carte is! List) return 'Scegli le carte da tenere';
    final mie = mani[playerId] ?? <Carta>[];
    final disponibili = <Carta>[...mie, ...pescate];
    final ids = carte.map((e) => '$e').toList();
    if (ids.length != mie.length) {
      return 'Devi tenere esattamente ${mie.length} carte';
    }
    final tenute = <Carta>[];
    for (final id in ids) {
      Carta? trovata;
      for (final c in disponibili) {
        if (c.id == id) trovata = c;
      }
      if (trovata == null) return 'Carta non disponibile';
      if (tenute.any((t) => t.id == id)) return 'Carta ripetuta';
      tenute.add(trovata);
    }
    final rimesse =
        disponibili.where((c) => !ids.contains(c.id)).toList(growable: false);
    mie
      ..clear()
      ..addAll(tenute);
    deck.addAll(rimesse);
    deck.shuffle(rng);
    pescate.clear();
    _nota('${_nome(playerId)} completa lo Scambio.');
    _pulisciAzione();
    _concludiTurno();
    return null;
  }

  // ------------------------------------------------------------- finestre ---

  void _apriSfida() {
    if (ruoloDichiarato == null) {
      _apriBlocco();
      return;
    }
    coda
      ..clear()
      ..addAll(_ordineDopo(attore!));
    if (coda.isEmpty) {
      _apriBlocco();
      return;
    }
    sub = 'sfida';
    waiting = coda.first;
  }

  void _apriBlocco() {
    if (azione == null || !ruoliBloccanti.containsKey(azione)) {
      _risolvi();
      return;
    }
    coda
      ..clear()
      ..addAll(_ordineDopo(attore!));
    if (coda.isEmpty) {
      _risolvi();
      return;
    }
    sub = 'blocco';
    waiting = coda.first;
  }

  void _avanzaFinestra() {
    if (coda.isNotEmpty) {
      waiting = coda.first;
      return;
    }
    switch (sub) {
      case 'sfida':
        _apriBlocco();
        break;
      case 'blocco':
        _risolvi();
        break;
      case 'sfidaBlocco':
        _nota('Nessuno sfida il blocco di ${_nome(bloccante)}: azione annullata.');
        _annulla();
        break;
      default:
        break;
    }
  }

  void _risolviSfida(String sfidante, String chi, String ruolo,
      {required bool blocco}) {
    final carte = mani[chi] ?? <Carta>[];
    final idx = carte.indexWhere((c) => c.role == ruolo);
    if (idx >= 0) {
      // Il ruolo c'è: la carta si mostra, torna nel mazzo e se ne pesca una.
      final mostrata = carte.removeAt(idx);
      deck.add(mostrata);
      deck.shuffle(rng);
      final nuova = _pesca();
      if (nuova != null) carte.add(nuova);
      _nota('${_nome(chi)} mostra ${_nomeRuolo(ruolo)}: '
          '${_nome(sfidante)} perde un\'influenza.');
      _perdiInfluenza(sfidante, blocco ? 'annulla' : 'continua');
    } else {
      _nota('${_nome(chi)} non ha ${_nomeRuolo(ruolo)}: '
          'perde un\'influenza.');
      _perdiInfluenza(chi, blocco ? 'risolvi' : 'annulla');
    }
  }

  void _perdiInfluenza(String playerId, String prosegui) {
    perdente = playerId;
    dopo = prosegui;
    coda.clear();
    sub = 'perdi';
    waiting = playerId;
  }

  void _dopoPerdita() {
    final d = dopo;
    perdente = null;
    dopo = null;
    switch (d) {
      case 'continua':
        _apriBlocco();
        break;
      case 'risolvi':
        _risolvi();
        break;
      case 'fine':
        _pulisciAzione();
        _concludiTurno();
        break;
      case 'annulla':
      default:
        _annulla();
        break;
    }
  }

  void _annulla() {
    _pulisciAzione();
    _concludiTurno();
  }

  // -------------------------------------------------------------- risolvere ---

  void _risolvi() {
    final tipo = azione;
    final a = attore;
    final t = bersaglio;
    coda.clear();
    if (tipo == null || a == null) {
      _pulisciAzione();
      _concludiTurno();
      return;
    }
    switch (tipo) {
      case 'reddito':
        _daiMonete(a, 1);
        break;
      case 'aiuto':
        _daiMonete(a, 2);
        break;
      case 'tassa':
        _daiMonete(a, 3);
        break;
      case 'colpo':
      case 'assassinio':
        if (t != null && _vivo(t)) {
          _pulisciAzione();
          _perdiInfluenza(t, 'fine');
          return;
        }
        _nota('Il bersaglio non è più in gioco.');
        break;
      case 'ruba':
        if (t != null && _vivo(t)) {
          final presi = min(2, monete[t] ?? 0);
          if (presi > 0) {
            monete[t] = (monete[t] ?? 0) - presi;
            monete[a] = (monete[a] ?? 0) + presi;
            _nota('${_nome(a)} ruba $presi monete a ${_nome(t)}.');
          } else {
            _nota('${_nome(t)} non ha monete da rubare.');
          }
        }
        break;
      case 'scambio':
        _apriScambio();
        return;
      default:
        break;
    }
    _pulisciAzione();
    _concludiTurno();
  }

  void _apriScambio() {
    final a = attore;
    if (a == null) {
      _pulisciAzione();
      _concludiTurno();
      return;
    }
    pescate.clear();
    for (var i = 0; i < 2; i++) {
      final c = _pesca();
      if (c == null) break;
      pescate.add(c);
    }
    if (pescate.isEmpty) {
      _nota('Il mazzo è vuoto: Scambio saltato.');
      _pulisciAzione();
      _concludiTurno();
      return;
    }
    _nota('${_nome(a)} pesca ${pescate.length} carte dal mazzo.');
    sub = 'scambio';
    waiting = a;
    turn = a;
  }

  void _daiMonete(String playerId, int quante) {
    monete[playerId] = (monete[playerId] ?? 0) + quante;
    _nota('${_nome(playerId)} prende $quante monete.');
  }

  // ----------------------------------------------------------------- turni ---

  void _concludiTurno() {
    _pulisciAzione();
    coda.clear();
    perdente = null;
    dopo = null;
    final prossimo = _prossimoVivo(turn);
    turn = prossimo;
    waiting = prossimo;
    sub = 'turn';
    if (prossimo != null) _nota('Tocca a ${_nome(prossimo)}.');
  }

  void _pulisciAzione() {
    azione = null;
    attore = null;
    bersaglio = null;
    ruoloDichiarato = null;
    bloccante = null;
    ruoloBlocco = null;
    pescate.clear();
  }

  /// Chi viene dopo [da] fra i giocatori ancora in gioco (per la finestra).
  List<String> _ordineDopo(String da, {String? escludi}) {
    final out = <String>[];
    if (seats.isEmpty) return out;
    final i = seats.indexWhere((s) => s.id == da);
    final start = i < 0 ? seats.length - 1 : i;
    for (var k = 1; k <= seats.length; k++) {
      final s = seats[(start + k) % seats.length];
      if (s.id == da || s.id == escludi) continue;
      if (!_vivo(s.id)) continue;
      out.add(s.id);
    }
    return out;
  }

  String? _prossimoVivo(String? da) {
    if (seats.isEmpty) return null;
    final i = seats.indexWhere((s) => s.id == da);
    final start = i < 0 ? seats.length - 1 : i;
    for (var k = 1; k <= seats.length; k++) {
      final s = seats[(start + k) % seats.length];
      if (_vivo(s.id)) return s.id;
    }
    return null;
  }

  bool _vivo(String id) {
    final s = seat(id);
    if (s == null || s.out) return false;
    return (mani[id] ?? const <Carta>[]).isNotEmpty;
  }

  bool _controllaVincitore() {
    final vivi = seats
        .where((s) => !s.out && (mani[s.id] ?? const <Carta>[]).isNotEmpty)
        .toList(growable: false);
    if (vivi.length > 1) return false;
    vincitore = vivi.isEmpty ? null : vivi.first.id;
    phase = PartyPhase.over;
    sub = 'over';
    turn = null;
    waiting = null;
    perdente = null;
    dopo = null;
    coda.clear();
    _pulisciAzione();
    if (vincitore != null) _nota('${_nome(vincitore)} vince la partita!');
    return true;
  }

  Carta? _pesca() {
    if (deck.isEmpty) return null;
    return deck.removeAt(0);
  }

  void _nota(String testo) {
    log.add(testo);
    while (log.length > 12) {
      log.removeAt(0);
    }
  }

  String _nome(String? id) {
    final s = seat(id ?? '');
    return s?.name ?? 'Giocatore';
  }

  String _nomeRuolo(String r) => coupNomi[r] ?? r;

  String _nomeAzione(String a) => coupAzioni[a] ?? a;

  // -------------------------------------------------------------- fughe ---

  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s == null || s.out) return;
    s.out = true;
    if (phase != PartyPhase.playing) return;
    final carte = mani[playerId] ?? <Carta>[];
    for (final c in carte) {
      scarti.add(c.role);
    }
    carte.clear();
    _nota('${s.name} lascia il tavolo.');
    if (_controllaVincitore()) return;
    _sistema();
  }

  /// Rimette in carreggiata la partita quando un giocatore sparisce.
  void _sistema() {
    if (phase != PartyPhase.playing) return;
    coda.removeWhere((id) => !_vivo(id));

    if (attore != null && !_vivo(attore!)) {
      _annulla();
      return;
    }
    if (bloccante != null && !_vivo(bloccante!)) {
      bloccante = null;
      ruoloBlocco = null;
      if (sub == 'sfidaBlocco') {
        _apriBlocco();
        return;
      }
    }
    if (sub == 'perdi' && (perdente == null || !_vivo(perdente!))) {
      _dopoPerdita();
      return;
    }
    if (sub == 'turn') {
      if (turn == null || !_vivo(turn!)) _concludiTurno();
      return;
    }
    if (waiting == null || !_vivo(waiting!)) {
      if (sub == 'scambio') {
        _apriScambio();
        return;
      }
      if (coda.isEmpty) {
        _avanzaFinestra();
      } else {
        waiting = coda.first;
      }
    }
  }

  // ----------------------------------------------------------------- viste ---

  @override
  Map<String, dynamic> publicView() {
    final players = seats.map((s) {
      return {
        'id': s.id,
        'name': s.name,
        'connected': s.connected,
        'out': s.out,
        'coins': monete[s.id] ?? 0,
        'cards': (mani[s.id] ?? const <Carta>[]).length,
      };
    }).toList(growable: false);

    return {
      'sub': sub,
      'turn': turn,
      'waiting': waiting,
      'perdi': perdente,
      'coda': coda.toList(growable: false),
      'mazzo': deck.length,
      'azione': azione == null
          ? null
          : {
              'tipo': azione,
              'attore': attore,
              'bersaglio': bersaglio,
              'ruolo': ruoloDichiarato,
            },
      'blocco': bloccante == null
          ? null
          : {
              'chi': bloccante,
              'ruolo': ruoloBlocco,
            },
      'scarti': scarti.toList(growable: false),
      'players': players,
      'log': log.length <= 4
          ? log.toList(growable: false)
          : log.sublist(log.length - 4),
      'result': phase == PartyPhase.over ? vincitore : null,
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final carte = mani[playerId] ?? const <Carta>[];
    final view = <String, dynamic>{
      'carte': [
        for (final c in carte) {'id': c.id, 'role': c.role},
      ],
      'monete': monete[playerId] ?? 0,
    };
    // Le carte pescate sono visibili solo a chi sta facendo lo Scambio.
    if (sub == 'scambio' && waiting == playerId) {
      view['pescate'] = [
        for (final c in pescate) {'id': c.id, 'role': c.role},
      ];
    }
    return view;
  }
}
