import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// How many cards a Dixit deck holds. Each card is an illustration, identified
/// by its index 0..35, which is also the index of its asset
/// (`assets/dixit/card_00.png` … `card_35.png`).
const int kDixitCarte = 36;

/// Points that win the match (Dixit standard: 30 with the board, 20 here for a
/// shorter match on a phone).
const int puntiPerVincere = 20;

/// Longest clue the storyteller may write.
const int kDixitTestoMax = 80;

/// The four public phases of a round, in order.
const String kDixitRacconto = 'racconto';
const String kDixitScelta = 'scelta';
const String kDixitVoto = 'voto';
const String kDixitRisultato = 'risultato';

/// Dixit — il narratore racconta una carta con un indizio, gli altri la
/// nascondono tra le loro e tutti votano quella vera.
///
/// One round:
///   1. `racconto` — the storyteller picks one card of their hand and writes a
///      short clue (max [kDixitTestoMax] characters).
///   2. `scelta` — every other player secretly picks one card of their own hand
///      that fits the clue. When everybody has chosen, the storyteller's card
///      plus all the chosen ones are shuffled into an anonymous list on the
///      table (`tavolo`).
///   3. `voto` — every non-storyteller votes the card they think is the
///      storyteller's. Nobody may vote their own card.
///   4. `risultato` — scoring, then the reveal: which card was whose and who
///      voted what. `prossimo` starts the next round.
///
/// The match ends when a seat reaches [puntiPerVincere] points.
class DixitGame extends PartyGame {
  DixitGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'dixit', seats: seats, rng: rng);

  /// Sub-phase of the round: [kDixitRacconto], [kDixitScelta], [kDixitVoto],
  /// [kDixitRisultato] (or `'over'` once the match is decided).
  String sub = kDixitRacconto;

  int round = 0;

  /// Seat telling the story this round; it rotates clockwise from the first
  /// seat of the table.
  String? narratore;

  /// Face-down draw pile (card ids, last element is the top).
  List<int> deck = [];

  /// Discard pile: cards already played in earlier rounds. When the deck runs
  /// out it is reshuffled back into the deck.
  final List<int> scarti = [];

  /// Secret hand of every seat, as card ids.
  final Map<String, List<int>> mani = {};

  /// The card the storyteller played this round (secret until the reveal).
  int? cartaRacconto;

  /// The clue: written by the storyteller, public from that moment on.
  String testo = '';

  /// Cards chosen in `scelta`, per seat. Secret until the reveal.
  final Map<String, int> scelte = {};

  /// The anonymous list of cards on the table, in shuffled order. Public, but
  /// it carries no owner until the reveal.
  List<int> tavolo = [];

  /// Votes cast in `voto`, per seat. Secret until the reveal.
  final Map<String, int> voti = {};

  /// Seats that had at least one card to choose from when `scelta` began.
  Set<String> deveScegliere = <String>{};

  /// Reveal of the last round: which card was whose, who voted what, the points.
  Map<String, dynamic>? rivelazione;

  /// Winner of the match, set when `phase == PartyPhase.over`.
  Map<String, dynamic>? result;

  @override
  String get title => 'Dixit';

  @override
  int get minPlayers => 3;

  @override
  int get maxPlayers => 6;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  /// Cards in hand: 6 with 3–4 players, 4 with 5–6 players.
  int get manoSize => seats.length <= 4 ? 6 : 4;

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    round = 0;
    result = null;
    rivelazione = null;
    deck = <int>[for (var i = 0; i < kDixitCarte; i++) i]..shuffle(rng);
    scarti.clear();
    mani.clear();
    for (final s in seats) {
      s.out = false;
      s.score = 0;
      mani[s.id] = <int>[];
    }
    _iniziaRound(narratore: seats.isEmpty ? null : seats.first.id);
  }

  void _iniziaRound({required String? narratore}) {
    round++;
    sub = kDixitRacconto;
    this.narratore = narratore;
    cartaRacconto = null;
    testo = '';
    scelte.clear();
    voti.clear();
    deveScegliere = <String>{};
    tavolo = <int>[];
    rivelazione = null;
    _rifornisci();
  }

  /// Everybody draws back up to [manoSize], reshuffling the discard pile when
  /// the deck runs out.
  void _rifornisci() {
    for (final s in seats) {
      final m = mani[s.id] ??= <int>[];
      while (m.length < manoSize) {
        final c = _pesca();
        if (c == null) break;
        m.add(c);
      }
    }
  }

  int? _pesca() {
    if (deck.isEmpty) _rimescolaScarti();
    if (deck.isEmpty) return null;
    return deck.removeLast();
  }

  /// The deck is empty: the discard pile becomes the new deck.
  void _rimescolaScarti() {
    if (scarti.isEmpty) return;
    deck = List<int>.of(scarti)..shuffle(rng);
    scarti.clear();
  }

  // ---------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over) return 'La partita è finita';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out) return 'Sei fuori dalla partita';
    switch (name) {
      case 'racconto':
        return _racconto(playerId, args);
      case 'scegli':
        return _scegli(playerId, args);
      case 'voto':
        return _voto(playerId, args);
      case 'prossimo':
        return _prossimo(playerId);
      default:
        return 'Azione sconosciuta';
    }
  }

  // 1. racconto

  String? _racconto(String playerId, Map<String, dynamic> args) {
    if (sub != kDixitRacconto) return 'Non è il momento del racconto';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (playerId != narratore) return 'Non sei il narratore';
    final carta = _carta(args['carta']);
    if (carta == null) return 'Carta non valida';
    final mano = mani[playerId] ?? const <int>[];
    if (!mano.contains(carta)) return 'Non hai questa carta in mano';
    final t = '${args['testo'] ?? ''}'.trim();
    if (t.isEmpty) return 'Scrivi un indizio per la tua carta';
    if (t.length > kDixitTestoMax) {
      return 'L\'indizio è troppo lungo (massimo $kDixitTestoMax caratteri)';
    }

    mani[playerId]!.remove(carta);
    cartaRacconto = carta;
    testo = t;
    sub = kDixitScelta;
    deveScegliere = <String>{
      for (final o in seats)
        if (o.id != narratore &&
            !o.out &&
            (mani[o.id] ?? const <int>[]).isNotEmpty)
          o.id,
    };
    // Nobody can choose (only possible if the deck were completely empty):
    // do not deadlock, go straight to the vote.
    if (deveScegliere.isEmpty) _apriTavolo();
    return null;
  }

  // 2. scelta

  String? _scegli(String playerId, Map<String, dynamic> args) {
    if (sub != kDixitScelta) return 'Non è il momento di scegliere una carta';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (playerId == narratore) return 'Il narratore non sceglie altre carte';
    if (scelte.containsKey(playerId)) return 'Hai già scelto la tua carta';
    final mano = mani[playerId] ?? const <int>[];
    if (mano.isEmpty) return 'Non hai carte in mano';
    final carta = _carta(args['carta']);
    if (carta == null) return 'Carta non valida';
    if (!mano.contains(carta)) return 'Non hai questa carta in mano';

    mani[playerId]!.remove(carta);
    scelte[playerId] = carta;
    if (deveScegliere.every(scelte.containsKey)) _apriTavolo();
    return null;
  }

  /// All the played cards, shuffled into the anonymous list on the table.
  void _apriTavolo() {
    final carte = <int>[
      if (cartaRacconto != null) cartaRacconto!,
      ...scelte.values,
    ];
    carte.shuffle(rng);
    tavolo = carte;
    sub = kDixitVoto;
  }

  // 3. voto

  String? _voto(String playerId, Map<String, dynamic> args) {
    if (sub != kDixitVoto) return 'Non è il momento di votare';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (playerId == narratore) return 'Il narratore non vota';
    if (voti.containsKey(playerId)) return 'Hai già votato';
    final carta = _carta(args['carta']);
    if (carta == null) return 'Carta non valida';
    if (!tavolo.contains(carta)) return 'Scegli una delle carte sul tavolo';
    if (scelte[playerId] == carta) return 'Non puoi votare la tua carta';

    voti[playerId] = carta;
    if (_elettori.every(voti.containsKey)) _risolvi();
    return null;
  }

  /// Every live seat but the storyteller: they choose and they vote.
  List<String> get _elettori =>
      [for (final s in seats) if (s.id != narratore && !s.out) s.id];

  // ----------------------------------------------------------------- fughe ---

  /// A seat whose grace period expired leaves the round: drop it from the
  /// awaited sets, and if that was the last thing the phase was waiting for,
  /// advance the round instead of waiting for a phone that never comes back.
  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    super.eliminate(playerId);
    if (s == null) return;
    if (phase != PartyPhase.playing) return;
    deveScegliere.remove(playerId);
    if (sub == kDixitRacconto) {
      // The storyteller vanished before writing the clue: the story passes to
      // the next live seat instead of waiting for a phone that is gone.
      if (playerId == narratore) narratore = _prossimoNarratore();
      return;
    }
    if (sub == kDixitScelta) {
      if (deveScegliere.every(scelte.containsKey)) _apriTavolo();
    } else if (sub == kDixitVoto) {
      if (_elettori.every(voti.containsKey)) _risolvi();
    }
  }

  // 4. risultato

  void _risolvi() {
    final narr = narratore;
    final elettori = _elettori;
    final giusti = <String>[
      for (final id in elettori)
        if (voti[id] == cartaRacconto) id,
    ];
    final punti = <String, int>{for (final s in seats) s.id: 0};
    final tuttiGiusti = elettori.isNotEmpty && giusti.length == elettori.length;
    final nessunoGiusto = giusti.isEmpty;

    if (nessunoGiusto || tuttiGiusti) {
      // Storyteller too obscure or too obvious: zero to them, two to everybody
      // else. No vote points in this case.
      for (final id in elettori) {
        punti[id] = (punti[id] ?? 0) + 2;
      }
    } else {
      if (narr != null) punti[narr] = (punti[narr] ?? 0) + 3;
      for (final id in giusti) {
        punti[id] = (punti[id] ?? 0) + 3;
      }
      for (final id in elettori) {
        final mia = scelte[id];
        final ricevuti = elettori.where((v) => voti[v] == mia).length;
        if (ricevuti > 0) punti[id] = (punti[id] ?? 0) + ricevuti;
      }
    }
    for (final s in seats) {
      s.score += punti[s.id] ?? 0;
    }

    rivelazione = <String, dynamic>{
      'round': round,
      'tipo': nessunoGiusto
          ? 'nessuno'
          : (tuttiGiusti ? 'tutti' : 'misto'),
      'punti': punti,
      'carte': [
        for (final c in tavolo) _cartaRivelata(c, elettori),
      ],
      'voti': [
        for (final v in elettori)
          {
            'chi': v,
            'nome': seat(v)?.name,
            'carta': voti[v],
            'giusto': voti[v] == cartaRacconto,
          },
      ],
    };

    sub = kDixitRisultato;
    _checkFine();
  }

  /// Who played [carta] — only called while building the reveal.
  String? _proprietario(int carta) {
    if (carta == cartaRacconto) return narratore;
    for (final e in scelte.entries) {
      if (e.value == carta) return e.key;
    }
    return null;
  }

  /// One row of the reveal: the card, whose it was, who voted for it.
  Map<String, dynamic> _cartaRivelata(int carta, List<String> elettori) {
    final owner = _proprietario(carta);
    return {
      'carta': carta,
      'owner': owner,
      'nome': owner == null ? null : seat(owner)?.name,
      'narratore': carta == cartaRacconto,
      'voti': [
        for (final v in elettori)
          if (voti[v] == carta) v,
      ],
    };
  }

  void _checkFine() {
    if (seats.isEmpty) return;
    var migliore = seats.first;
    for (final s in seats) {
      if (s.score > migliore.score) migliore = s;
    }
    if (migliore.score < puntiPerVincere) return;
    final classifica = seats.toList()
      ..sort((a, b) {
        final c = b.score.compareTo(a.score);
        if (c != 0) return c;
        return seats.indexOf(a).compareTo(seats.indexOf(b));
      });
    phase = PartyPhase.over;
    sub = 'over';
    result = <String, dynamic>{
      'vincitore': migliore.id,
      'nome': migliore.name,
      'punti': migliore.score,
      'classifica': [
        for (final s in classifica)
          {'seat': s.id, 'nome': s.name, 'punti': s.score},
      ],
    };
  }

  // ------------------------------------------------------------- next round ---

  String? _prossimo(String playerId) {
    if (sub != kDixitRisultato) return 'Il round non è finito';
    if (seat(playerId) == null) return 'Giocatore sconosciuto';
    scarti.addAll(tavolo);
    _iniziaRound(narratore: _prossimoNarratore());
    return null;
  }

  String? _prossimoNarratore() {
    if (seats.isEmpty) return null;
    final i = seats.indexWhere((s) => s.id == narratore);
    // The next storyteller is the next live seat clockwise.
    final base = i < 0 ? -1 : i;
    for (var k = 1; k <= seats.length; k++) {
      final s = seats[(base + k) % seats.length];
      if (!s.out) return s.id;
    }
    return seats.first.id;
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
        'score': s.score,
        'narratore': s.id == narratore,
        'handCount': (mani[s.id] ?? const <int>[]).length,
        'haScelto': scelte.containsKey(s.id),
        'haVotato': voti.containsKey(s.id),
      };
    }).toList(growable: false);

    return {
      'round': round,
      'sub': sub,
      'narratore': narratore,
      'testo': testo,
      'manoSize': manoSize,
      'puntiPerVincere': puntiPerVincere,
      'deckCount': deck.length,
      'scartiCount': scarti.length,
      'tavolo': List<int>.of(tavolo),
      'scelti': scelte.keys.toList(growable: false),
      'votato': voti.keys.toList(growable: false),
      'attesaScelte':
          deveScegliere.where((id) => !scelte.containsKey(id)).length,
      'attesaVoti': _elettori.where((id) => !voti.containsKey(id)).length,
      'players': players,
      'rivelazione': rivelazione,
      'result': result,
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final mano = mani[playerId] ?? const <int>[];
    final sonoNarratore = playerId == narratore;
    final mio = seat(playerId);
    final vivo = mio != null && !mio.out;
    final possoRaccontare = phase == PartyPhase.playing &&
        sub == kDixitRacconto &&
        sonoNarratore &&
        vivo &&
        mano.isNotEmpty;
    final possoScegliere = phase == PartyPhase.playing &&
        sub == kDixitScelta &&
        !sonoNarratore &&
        vivo &&
        deveScegliere.contains(playerId) &&
        !scelte.containsKey(playerId) &&
        mano.isNotEmpty;
    final possoVotare = phase == PartyPhase.playing &&
        sub == kDixitVoto &&
        !sonoNarratore &&
        vivo &&
        !voti.containsKey(playerId);
    final votabili = possoVotare
        ? [
            for (final c in tavolo)
              if (c != scelte[playerId]) c,
          ]
        : const <int>[];

    return {
      'mano': List<int>.of(mano),
      'sonoNarratore': sonoNarratore,
      if (sonoNarratore) 'cartaRacconto': cartaRacconto,
      'scelta': scelte[playerId],
      'voto': voti[playerId],
      'puoiRaccontare': possoRaccontare,
      'puoiScegliere': possoScegliere,
      'puoiVotare': possoVotare,
      'carteVotabili': votabili,
    };
  }

  /// Card id from an intent argument; null when it is not a whole number.
  int? _carta(dynamic v) {
    if (v is int) return v;
    if (v is num) {
      if (!v.isFinite) return null;
      return v == v.truncateToDouble() ? v.toInt() : null;
    }
    if (v is String) return int.tryParse(v.trim());
    return null;
  }
}
