import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// The 22 places of Spyfall. The names travel over the wire, so they must stay
/// plain strings in Italian.
const List<String> spyfallLuoghi = [
  'Aeroporto',
  'Banca',
  'Biblioteca',
  'Cantiere',
  'Casinò',
  'Cimitero',
  'Cinema',
  'Circo',
  'Crociera',
  'Fabbrica',
  'Hotel',
  'Mercato',
  'Museo',
  'Ospedale',
  'Piscina',
  'Prigione',
  'Ristorante',
  'Scuola',
  'Spiaggia',
  'Stazione',
  'Teatro',
  'Università',
];

/// Seconds of conversation before the spy wins on time.
const int spyfallDurata = 360;

/// Nome del vincitore nei risultati.
const String spyfallSpia = 'spia';
const String spyfallGiocatori = 'giocatori';

/// Spyfall — tutti sanno dove sono, tranne uno.
///
/// A round: one seat is secretly the spy, all the others share a location and
/// must talk about it without giving it away. The countdown runs in public:
/// when it reaches zero the spy has got away. Any player may open a vote
/// ('accusa'); when everybody voted, the most voted seat is accused — right
/// target means the players win, wrong target or a tie means the spy wins. The
/// spy may instead name the location at any time: right wins on the spot,
/// wrong loses.
///
/// The public state machine (`sub`) is:
///   * `turno` — players question each other out loud, the clock runs
///   * `voto` — a vote is open, the clock keeps running
///   * `indovina` — reserved: the spy is naming the location
///   * `over` — the round is decided, `publicView()['result']` holds the winner
class SpyfallGame extends PartyGame {
  SpyfallGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'spyfall', seats: seats, rng: rng);

  /// Sub-phase of the match: 'turno', 'voto', 'indovina', 'over'.
  String sub = 'turno';

  /// How many matches have been dealt with this game object (rematch counter).
  int round = 0;

  /// The place everybody but the spy is in.
  String? luogo;

  /// Seat id of the spy for this round.
  String? spia;

  /// Seconds left on the public clock.
  int timeLeft = spyfallDurata;

  /// Milliseconds left, kept apart so sub-second ticks are not lost.
  int _msLeft = spyfallDurata * 1000;

  /// Who voted: seat id -> accused seat id, or 'nessuno'.
  final Map<String, String> voti = {};

  /// Who opened the vote.
  String? accusatore;

  /// Winner of the round, set when `phase == PartyPhase.over`:
  /// `{vincitore, spia, luogo, motivo, voti}`.
  Map<String, dynamic>? result;

  @override
  String get title => 'Spyfall';

  @override
  int get minPlayers => 4;

  @override
  int get maxPlayers => 8;

  @override
  bool get usesClock => true;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  /// Seats that still take part: the ones knocked out by a disconnect stay out
  /// of the vote, otherwise the round could never reach a result.
  List<PartySeat> get votanti =>
      seats.where((s) => !s.out).toList(growable: false);

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    sub = 'turno';
    round++;
    timeLeft = spyfallDurata;
    _msLeft = spyfallDurata * 1000;
    voti.clear();
    accusatore = null;
    result = null;
    for (final s in seats) {
      s.out = false;
      s.score = 0;
    }
    luogo = spyfallLuoghi[rng.nextInt(spyfallLuoghi.length)];
    spia = seats.isEmpty ? null : seats[rng.nextInt(seats.length)].id;
  }

  // ----------------------------------------------------------------- clock ---

  @override
  void tick(Duration dt) {
    if (phase != PartyPhase.playing) return;
    // The clock runs during the turn and while a vote is open: a table that
    // never votes must not freeze the countdown for ever.
    if (sub != 'turno' && sub != 'voto') return;
    if (_msLeft <= 0) return;
    _msLeft -= dt.inMilliseconds;
    if (_msLeft <= 0) {
      _msLeft = 0;
      timeLeft = 0;
      _finisci(
        vincitore: spyfallSpia,
        motivo: sub == 'voto'
            ? 'Tempo scaduto durante la votazione: la spia la fa franca'
            : 'Tempo scaduto: la spia non è stata scoperta',
      );
      return;
    }
    timeLeft = (_msLeft / 1000).ceil();
  }

  // ---------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    switch (name) {
      case 'accusa':
        return _accusa(playerId);
      case 'voto':
        return _vota(playerId, args['bersaglio']);
      case 'indovina':
        return _indovina(playerId, args['luogo']);
      default:
        return 'Azione sconosciuta';
    }
  }

  String? _accusa(String playerId) {
    if (phase == PartyPhase.over) return 'La partita è finita';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out) return 'Sei fuori dalla partita';
    if (sub != 'turno') return 'La votazione è già aperta';
    sub = 'voto';
    accusatore = playerId;
    voti.clear();
    return null;
  }

  String? _vota(String playerId, dynamic rawBersaglio) {
    if (phase == PartyPhase.over) return 'La partita è finita';
    if (sub != 'voto') return 'Non c\'è una votazione in corso';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out) return 'Sei fuori dalla partita';
    if (voti.containsKey(playerId)) return 'Hai già votato';

    final bersaglio = _testo(rawBersaglio);
    if (bersaglio == null) return 'Scegli chi accusare';
    if (bersaglio != 'nessuno') {
      final t = seat(bersaglio);
      if (t == null) return 'Bersaglio non valido';
      if (t.out) return '${t.name} non è più in gioco';
    }
    voti[playerId] = bersaglio;

    // Everybody still in the game has to have their say.
    final attesi = votanti.map((p) => p.id).toSet();
    if (voti.keys.toSet().containsAll(attesi)) _scrutina();
    return null;
  }

  // ---------------------------------------------------------- seat lifecycle ---

  /// A phone is gone for good: the seat leaves the vote and, if it was the last
  /// one missing, the count is closed here instead of waiting for ever.
  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s == null || s.out) return;
    super.eliminate(playerId);
    if (phase != PartyPhase.playing) return;
    if (sub == 'voto') _forseScrutina();
  }

  /// Closes the vote when every seat that is still in the game has voted.
  void _forseScrutina() {
    if (sub != 'voto') return;
    final attesi = votanti.map((p) => p.id).toSet();
    if (voti.keys.toSet().containsAll(attesi)) _scrutina();
  }

  String? _indovina(String playerId, dynamic rawLuogo) {
    if (phase == PartyPhase.over) return 'La partita è finita';
    if (playerId != spia) return 'Solo la spia può indovinare il luogo';
    if (sub != 'turno' && sub != 'voto') {
      return 'Non è il momento di indovinare';
    }
    final nome = _testo(rawLuogo);
    if (nome == null || !spyfallLuoghi.contains(nome)) {
      return 'Luogo non valido';
    }
    if (nome == luogo) {
      _finisci(
        vincitore: spyfallSpia,
        motivo: 'La spia ha indovinato il luogo',
      );
    } else {
      _finisci(
        vincitore: spyfallGiocatori,
        motivo: 'La spia ha sbagliato il luogo',
      );
    }
    return null;
  }

  // ------------------------------------------------------------- internals ---

  String? _testo(dynamic v) {
    if (v == null) return null;
    final s = '$v'.trim();
    if (s.isEmpty || s == 'null') return null;
    return s;
  }

  /// Counts the votes: one clear leader is accused, anything else frees the
  /// spy. The spy is never accused "by mistake" — that is the whole tension of
  /// the game.
  void _scrutina() {
    final conteggi = <String, int>{};
    for (final e in voti.entries) {
      // Il voto di un seat che ha lasciato il tavolo non conta più.
      if (seat(e.key)?.out ?? true) continue;
      final b = e.value;
      if (b == 'nessuno') continue;
      conteggi[b] = (conteggi[b] ?? 0) + 1;
    }
    if (conteggi.isEmpty) {
      _finisci(
        vincitore: spyfallSpia,
        motivo: 'Nessuno ha accusato nessuno: la spia la fa franca',
      );
      return;
    }
    var maxVoti = 0;
    for (final c in conteggi.values) {
      maxVoti = max(maxVoti, c);
    }
    final primi = [
      for (final e in conteggi.entries)
        if (e.value == maxVoti) e.key,
    ];
    if (primi.length != 1) {
      _finisci(
        vincitore: spyfallSpia,
        motivo: 'Votazione in parità: la spia la fa franca',
      );
      return;
    }
    final accusato = primi.first;
    if (accusato == spia) {
      _finisci(
        vincitore: spyfallGiocatori,
        motivo: 'I giocatori hanno scoperto la spia',
      );
    } else {
      _finisci(
        vincitore: spyfallSpia,
        motivo: 'I giocatori hanno accusato un innocente',
      );
    }
  }

  void _finisci({required String vincitore, required String motivo}) {
    phase = PartyPhase.over;
    sub = 'over';
    result = {
      'vincitore': vincitore,
      'spia': spia,
      'luogo': luogo,
      'motivo': motivo,
      'voti': Map<String, String>.from(voti),
    };
  }

  // ----------------------------------------------------------------- views ---

  @override
  Map<String, dynamic> publicView() {
    final players = seats.map((s) {
      return {
        'id': s.id,
        'name': s.name,
        'connected': s.connected,
        'out': s.out,
        'haVotato': voti.containsKey(s.id),
      };
    }).toList(growable: false);

    return {
      'round': round,
      'timeLeft': timeLeft,
      'durata': spyfallDurata,
      'accusatore': accusatore,
      'hannoVotato': voti.length,
      'devonoVotare': votanti.length,
      'players': players,
      'result': result,
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    // Chi non è seduto (per esempio il telefono host, che chiede viewFor('host'))
    // non deve ricevere nulla: nemmeno il luogo segreto.
    if (seat(playerId) == null) return <String, dynamic>{};
    final sonoSpia = playerId == spia;
    return {
      'ruolo': sonoSpia ? 'spia' : 'giocatore',
      // The spy gets no location: only the list, so they can try to guess.
      'luogo': sonoSpia ? null : luogo,
      if (sonoSpia) 'luoghi': spyfallLuoghi,
      'votato': voti[playerId],
      'puoAccusare': phase == PartyPhase.playing && sub == 'turno',
      'puoVotare': phase == PartyPhase.playing &&
          sub == 'voto' &&
          !voti.containsKey(playerId),
      'puoIndovinare': sonoSpia &&
          phase == PartyPhase.playing &&
          (sub == 'turno' || sub == 'voto'),
    };
  }
}
