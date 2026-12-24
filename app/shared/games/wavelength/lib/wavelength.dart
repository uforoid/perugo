import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// One spectrum card: two opposite labels on a 0..100 scale.
class SpectrumCard {
  const SpectrumCard(this.sinistra, this.destra);

  /// Label at 0.
  final String sinistra;

  /// Label at 100.
  final String destra;

  Map<String, dynamic> toJson() => {'sinistra': sinistra, 'destra': destra};
}

/// The built-in Italian spectrum cards (all family friendly).
const List<SpectrumCard> wavelengthCards = [
  SpectrumCard('Sovrastimato', 'Sottostimato'),
  SpectrumCard('Buono', 'Cattivo'),
  SpectrumCard('Caldo', 'Freddo'),
  SpectrumCard('Noioso', 'Divertente'),
  SpectrumCard('Sottile', 'Volgare'),
  SpectrumCard('Overrated', 'Underrated'),
  SpectrumCard('Crudo', 'Cotto'),
  SpectrumCard('Utile', 'Inutile'),
  SpectrumCard('Vecchio', 'Nuovo'),
  SpectrumCard('Costa poco', 'Costa tanto'),
  SpectrumCard('Sano', 'Malsano'),
  SpectrumCard('Dolce', 'Salato'),
  SpectrumCard('Soffice', 'Duro'),
  SpectrumCard('Lento', 'Veloce'),
  SpectrumCard('Piccolo', 'Gigante'),
  SpectrumCard('Pesante', 'Leggero'),
  SpectrumCard('Semplice', 'Complicato'),
  SpectrumCard('Sicuro', 'Pericoloso'),
  SpectrumCard('Sobrio', 'Eccentrico'),
  SpectrumCard('Triste', 'Allegro'),
  SpectrumCard('Elegante', 'Trasandato'),
  SpectrumCard('Da spiaggia', 'Da montagna'),
  SpectrumCard('Cibo per bambini', 'Cibo per adulti'),
  SpectrumCard('Costa fatica', 'Viene facile'),
  SpectrumCard('Profumato', 'Puzzolente'),
  SpectrumCard('Musica da ascensore', 'Musica da concerto'),
  SpectrumCard('Animale domestico', 'Animale selvatico'),
  SpectrumCard('Utensile', 'Giocattolo'),
  SpectrumCard('Reale', 'Immaginario'),
  SpectrumCard('Sfortuna', 'Fortuna'),
  SpectrumCard('Disordinato', 'Ordinato'),
  SpectrumCard('Notte', 'Giorno'),
  SpectrumCard('Antipatico', 'Simpatico'),
  SpectrumCard('Inverno', 'Estate'),
  SpectrumCard('Da aperitivo', 'Da dopo cena'),
  SpectrumCard('Verità', 'Bugia'),
  SpectrumCard('Da museo', 'Da discoteca'),
  SpectrumCard('Si capisce subito', 'Ha bisogno di spiegazioni'),
  SpectrumCard('Da solo', 'In compagnia'),
  SpectrumCard('Ninna nanna', 'Musica da stadio'),
];

/// Points scored for a distance between the dial and the target.
int puntiPerDistanza(int distanza) {
  final d = distanza.abs();
  if (d <= 5) return 4;
  if (d <= 10) return 3;
  if (d <= 15) return 2;
  if (d <= 20) return 1;
  return 0;
}

/// Wavelength — a cooperative game of reading each other's minds.
///
/// All players share **one** score. Each round has an `indovino` (psychic),
/// rotating by seat: they see a spectrum card and a hidden target wedge on the
/// 0..100 scale, and give a one-line clue. Everybody else estimates where the
/// target sits; the team's dial is the **mean** of the estimates. The closer the
/// dial lands to the target, the more points the team scores. Reaching
/// [obiettivo] points wins; the match ends after [maxRounds] rounds anyway.
///
/// Public state machine (`sub`):
///   * `indizio` — the psychic must send a clue (<= 60 characters)
///   * `stima` — everybody but the psychic sends an estimate 0..100
///   * `risultato` — dial, target and points revealed; `prossimo` starts the
///     next round
///   * `over` — the match is decided, `publicView()['result']` holds the outcome
class WavelengthGame extends PartyGame {
  WavelengthGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'wavelength', seats: seats, rng: rng);

  /// Shared team score needed to win the match.
  static const int obiettivo = 20;

  /// Hard cap on rounds: after this round the match ends anyway.
  static const int maxRounds = 8;

  /// Longest clue the psychic may send.
  static const int maxClueLength = 60;

  /// The target wedge never sits on the very edge of the scale.
  static const int minBersaglio = 12;
  static const int maxBersaglio = 88;

  /// Sub-phase of the match: 'indizio', 'stima', 'risultato', 'over'.
  String sub = 'indizio';

  int round = 0;

  /// Shared team score. Mirrored into every `seats[].score`.
  int punteggio = 0;

  /// The psychic of the current round.
  String? indovino;

  /// The spectrum card of the current round (public).
  SpectrumCard? carta;

  /// Hidden target position of the current round. Only the psychic sees it
  /// before it is revealed at the end of the round.
  int bersaglio = 50;

  /// The clue sent by the psychic (empty while they are still thinking).
  String indizio = '';

  /// Estimates given so far: seat id -> 0..100.
  final Map<String, int> stime = {};

  /// The team's dial, computed from the mean of the estimates. Null until
  /// every estimate is in.
  int? media;

  /// Outcome of the last finished round.
  Map<String, dynamic>? lastResult;

  /// Final outcome, set when `phase == PartyPhase.over`.
  Map<String, dynamic>? result;

  /// Shuffled indices of the cards still to be drawn.
  final List<int> _deck = [];

  @override
  String get title => 'Wavelength';

  @override
  int get minPlayers => 3;

  @override
  int get maxPlayers => 8;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  /// True once the target and the dial may be shown to everybody.
  bool get svelato => sub == 'risultato' || sub == 'over';

  /// Seats that must send an estimate this round (everybody but the psychic).
  List<PartySeat> get estimatori => seats
      .where((s) => !s.out && s.id != indovino)
      .toList(growable: false);

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    round = 0;
    punteggio = 0;
    media = null;
    lastResult = null;
    result = null;
    indovino = null;
    carta = null;
    indizio = '';
    stime.clear();
    _deck
      ..clear()
      ..addAll(List<int>.generate(wavelengthCards.length, (i) => i))
      ..shuffle(rng);
    for (final s in seats) {
      s.out = false;
      s.score = 0;
    }
    _startRound();
  }

  void _startRound() {
    round++;
    sub = 'indizio';
    indizio = '';
    stime.clear();
    media = null;
    bersaglio =
        minBersaglio + rng.nextInt(maxBersaglio - minBersaglio + 1);
    if (_deck.isEmpty) {
      _deck
        ..addAll(List<int>.generate(wavelengthCards.length, (i) => i))
        ..shuffle(rng);
    }
    carta = wavelengthCards[_deck.removeLast()];
    // The psychic rotates by seat: each round the role steps to the next live
    // seat clockwise after the previous psychic (never twice in a row, and no
    // jump when somebody drops out).
    indovino = _prossimoIndovino();
  }

  /// The next live seat after the current psychic; the current psychic is kept
  /// so the rotation does not depend on the absolute round number.
  String? _prossimoIndovino() {
    if (seats.isEmpty) return null;
    final corrente = indovino;
    final i = corrente == null ? -1 : seats.indexWhere((s) => s.id == corrente);
    final base = i < 0 ? -1 : i;
    for (var k = 1; k <= seats.length; k++) {
      final s = seats[(base + k) % seats.length];
      if (!s.out) return s.id;
    }
    return null;
  }

  // ---------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out) return 'Sei fuori dalla partita';
    switch (name) {
      case 'indizio':
        return _giveClue(playerId, args['testo']);
      case 'stima':
        return _estimate(playerId, args['valore']);
      case 'prossimo':
        return _nextRound();
      default:
        return 'Azione sconosciuta';
    }
  }

  String? _giveClue(String playerId, dynamic raw) {
    if (phase == PartyPhase.over) return 'La partita è finita';
    if (sub != 'indizio') return 'L\'indizio è già stato dato';
    if (playerId != indovino) {
      // If the psychic dropped out, the role passes to the first live seat that
      // tries to give the clue: otherwise the round could never start.
      if (!_indovinoAssente) return 'Solo l\'indovino può dare l\'indizio';
      indovino = playerId;
    }
    final testo = raw == null ? '' : '$raw'.trim();
    if (testo.isEmpty) return 'Scrivi un indizio';
    if (testo.length > maxClueLength) {
      return 'L\'indizio è troppo lungo: massimo $maxClueLength caratteri';
    }
    indizio = testo;
    sub = 'stima';
    return null;
  }

  String? _estimate(String playerId, dynamic raw) {
    if (phase == PartyPhase.over) return 'La partita è finita';
    if (sub != 'stima') return 'Non è il momento di stimare';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out) return 'Sei fuori dalla partita';
    if (playerId == indovino) return 'L\'indovino non stima';
    final valore = _asInt(raw);
    if (valore == null) return 'Stima non valida: serve un numero da 0 a 100';
    if (valore < 0 || valore > 100) return 'La stima va da 0 a 100';
    if (stime.containsKey(playerId)) return 'Hai già dato la tua stima';
    stime[playerId] = valore;
    if (_tutteLeStime()) _resolve();
    return null;
  }

  /// A seat dropped out. If the round was only waiting for its estimate, the
  /// round resolves now instead of staying stuck in `stima`; if the psychic is
  /// the one who vanished, the role (and with it the wedge) passes to the next
  /// live seat, so the round can still be played.
  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    super.eliminate(playerId);
    if (s == null) return;
    if (phase != PartyPhase.playing || svelato) return;
    if (sub == 'indizio' && playerId == indovino) {
      final nuovo = _prossimoIndovino();
      if (nuovo != null) indovino = nuovo;
    }
    if (sub == 'stima' && _tutteLeStime()) _resolve();
  }

  /// True while the psychic seat is empty or gone: in that case the clue is
  /// taken by whoever is still at the table.
  bool get _indovinoAssente {
    final i = indovino;
    if (i == null) return true;
    final s = seat(i);
    return s == null || s.out;
  }

  String? _nextRound() {
    if (phase == PartyPhase.over) return 'La partita è finita';
    if (sub != 'risultato') return 'Il round non è ancora finito';
    _startRound();
    return null;
  }

  // ------------------------------------------------------------- internals ---

  int? _asInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) {
      if (!raw.isFinite) return null;
      return raw == raw.roundToDouble() ? raw.toInt() : null;
    }
    final s = raw == null ? '' : '$raw'.trim();
    if (s.isEmpty) return null;
    final i = int.tryParse(s);
    if (i != null) return i;
    final d = double.tryParse(s);
    if (d == null || !d.isFinite || d != d.roundToDouble()) return null;
    return d.toInt();
  }

  bool _tutteLeStime() {
    final list = estimatori;
    if (list.isEmpty) return true;
    return list.every((s) => stime.containsKey(s.id));
  }

  /// Everybody has estimated: the dial is the rounded mean of the estimates and
  /// the team scores by how close it lands to the target.
  void _resolve() {
    final voti = [
      for (final s in estimatori)
        if (stime.containsKey(s.id)) stime[s.id]!
    ];
    if (voti.isEmpty) {
      media = 50;
    } else {
      final somma = voti.fold<int>(0, (a, b) => a + b);
      media = (somma / voti.length).round();
    }
    final dial = media!;
    final distanza = (dial - bersaglio).abs();
    final punti = puntiPerDistanza(distanza);
    punteggio += punti;
    // Cooperative: the shared score is written on every seat.
    for (final s in seats) {
      s.score = punteggio;
    }
    lastResult = {
      'round': round,
      'indovino': indovino,
      'indizio': indizio,
      'media': dial,
      'bersaglio': bersaglio,
      'distanza': distanza,
      'punti': punti,
      'punteggio': punteggio,
      'obiettivo': obiettivo,
    };
    sub = 'risultato';
    if (punteggio >= obiettivo || round >= maxRounds) _finish();
  }

  void _finish() {
    phase = PartyPhase.over;
    sub = 'over';
    result = {
      'punteggio': punteggio,
      'obiettivo': obiettivo,
      'vittoria': punteggio >= obiettivo,
      'round': round,
    };
  }

  // ----------------------------------------------------------------- views ---

  @override
  Map<String, dynamic> publicView() {
    final c = carta;
    return {
      'round': round,
      'maxRounds': maxRounds,
      'punteggio': punteggio,
      'obiettivo': obiettivo,
      'indovino': indovino,
      'carta': c == null ? null : c.toJson(),
      'indizio': indizio.isEmpty ? null : indizio,
      // The individual estimates stay secret until the round is resolved: the
      // last estimator must not be able to steer the mean. Only the counts are
      // public while the round is open; each player sees their own estimate in
      // their private view.
      if (svelato) 'stime': Map<String, int>.from(stime),
      'stimeAttese': estimatori.length,
      'stimeRicevute': stime.length,
      if (svelato) 'media': media,
      if (svelato) 'bersaglio': bersaglio,
      'lastResult': lastResult,
      'result': result,
      'players': [
        for (final s in seats)
          {
            'id': s.id,
            'name': s.name,
            'connected': s.connected,
            'out': s.out,
            'score': s.score,
            'indovino': s.id == indovino,
            'stimato': stime.containsKey(s.id),
          }
      ],
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final sonoIndovino = playerId == indovino;
    final mio = seat(playerId);
    final vivo = mio != null && !mio.out;
    final possoIndiziare = phase == PartyPhase.playing &&
        sub == 'indizio' &&
        vivo &&
        (sonoIndovino || _indovinoAssente);
    return {
      // The wedge is the psychic's secret: it travels only to their phone, and
      // only until the round is revealed.
      if (sonoIndovino && !svelato) 'bersaglio': bersaglio,
      'sonoIndovino': sonoIndovino,
      'miaStima': stime[playerId],
      'possoIndiziare': possoIndiziare,
      'possoStimare': phase == PartyPhase.playing &&
          sub == 'stima' &&
          vivo &&
          !sonoIndovino &&
          !stime.containsKey(playerId),
      'maxClueLength': maxClueLength,
    };
  }
}
