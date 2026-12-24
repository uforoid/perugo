import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// The five suits, in the fixed order used by the fireworks table.
const List<String> hanabiSuits = ['rosso', 'giallo', 'verde', 'blu', 'bianco'];

/// Italian label for each suit (the app speaks Italian).
const Map<String, String> hanabiSuitLabels = {
  'rosso': 'Rosso',
  'giallo': 'Giallo',
  'verde': 'Verde',
  'blu': 'Blu',
  'bianco': 'Bianco',
};

/// Card counts per suit: 1,1,1,2,2,3,3,4,4,5.
const List<int> hanabiSuitValues = [1, 1, 1, 2, 2, 3, 3, 4, 4, 5];

/// One card of the deck.
///
/// [id] is opaque on purpose: it is what clue marks are keyed on, so it must
/// never say anything about the card itself.
class HanabiCard {
  HanabiCard({required this.id, required this.suit, required this.value});

  final String id;
  final String suit;
  final int value;

  Map<String, dynamic> toJson() => {'id': id, 'suit': suit, 'value': value};
}

/// Hanabi — a cooperative fireworks show.
///
/// Everybody sees everybody else's cards but never their own. On your turn you
/// either play a card (it must be the next number of its suit), discard a card
/// to win back an info token, or spend an info token to mark a colour or a
/// number in somebody else's hand. Three mistakes lose the show; when the deck
/// runs out everybody gets one last turn and the score is the number of cards
/// laid down in order (0..25).
class HanabiGame extends PartyGame {
  HanabiGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'hanabi', seats: seats, rng: rng);

  /// Info tokens handed out at the start of a match.
  static const int maxInfo = 8;

  /// Mistakes the show survives: the third one ends it.
  static const int maxStrikes = 3;

  /// Five suits of five numbers: the perfect score.
  static const int maxScore = 25;

  /// Sub-phase of the match: 'turn' while somebody has to act, 'over' at the end.
  String sub = 'turn';

  String? turn;

  /// Cards still to be drawn. The last element is the top of the deck.
  final List<HanabiCard> deck = [];

  /// Every player's cards, in hand order. Everybody may see all of them except
  /// their own: the redaction happens in [privateView].
  final Map<String, List<HanabiCard>> hands = {};

  /// Highest card laid down per suit (0 = the pile is still empty).
  final Map<String, int> played = {};

  /// Public clue marks, keyed by card id: {'colore': 'rosso'} / {'numero': 3}.
  final Map<String, Map<String, dynamic>> marks = {};

  /// Cards thrown away (discards and wrong plays), newest last.
  final List<Map<String, dynamic>> discards = [];

  /// Every mistake of the match: {by, seme, numero}.
  final List<Map<String, dynamic>> mistakes = [];

  int info = maxInfo;
  int strikes = 0;

  /// Turns left once the deck is empty, null while the deck still has cards.
  int? endgameTurns;

  /// Final result, filled in when the match ends.
  Map<String, dynamic>? result;

  /// Last action, so the table can show and animate it.
  Map<String, dynamic>? lastMove;

  @override
  String get title => 'Hanabi';

  @override
  int get minPlayers => 2;

  @override
  int get maxPlayers => 5;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  /// How many cards each player is dealt: 5 with 2-3 players, 4 with 4-5.
  int get cardsPerPlayer => seats.length <= 3 ? 5 : 4;

  /// Cards laid down in order, 0..25.
  int get score {
    var total = 0;
    for (final s in hanabiSuits) {
      total += played[s] ?? 0;
    }
    return total;
  }

  List<HanabiCard> handOf(String playerId) =>
      hands[playerId] ?? const <HanabiCard>[];

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    sub = 'turn';
    deck.clear();
    hands.clear();
    played.clear();
    marks.clear();
    discards.clear();
    mistakes.clear();
    info = maxInfo;
    strikes = 0;
    endgameTurns = null;
    result = null;
    lastMove = null;

    final shuffled = <HanabiCard>[];
    for (final s in hanabiSuits) {
      for (final v in hanabiSuitValues) {
        shuffled.add(HanabiCard(id: 'tmp', suit: s, value: v));
      }
    }
    shuffled.shuffle(rng);
    // Ids are handed out after the shuffle, so they say nothing about the card.
    for (var i = 0; i < shuffled.length; i++) {
      deck.add(HanabiCard(id: 'c$i', suit: shuffled[i].suit, value: shuffled[i].value));
    }
    for (final s in hanabiSuits) {
      played[s] = 0;
    }
    for (final s in seats) {
      s.out = false;
      s.score = 0;
    }
    final per = cardsPerPlayer;
    for (final s in seats) {
      final hand = <HanabiCard>[];
      for (var i = 0; i < per; i++) {
        if (deck.isEmpty) break;
        hand.add(deck.removeLast());
      }
      hands[s.id] = hand;
    }
    turn = seats.isEmpty ? null : seats.first.id;
  }

  // ---------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over || sub == 'over') return 'La partita è finita';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out) return 'Non stai più giocando';
    if (sub != 'turn') return 'Non è il momento di giocare';
    if (playerId != turn) return 'Non è il tuo turno';
    switch (name) {
      case 'gioca':
        return _play(playerId, '${args['carta']}');
      case 'scarta':
        return _discard(playerId, '${args['carta']}');
      case 'indizio':
        return _clue(playerId, args);
      default:
        return 'Azione sconosciuta';
    }
  }

  /// The grace period expired: this seat is gone for good. The show goes on
  /// with whoever is left, and the turn never stays on an empty chair.
  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s == null) return;
    super.eliminate(playerId);
    if (phase != PartyPhase.playing || sub != 'turn') return;
    final live = seats.where((x) => !x.out).toList(growable: false);
    if (live.isEmpty) {
      _finish(defeated: true);
      return;
    }
    if (turn == null || seat(turn!) == null || seat(turn!)!.out) {
      turn = _nextSeat(turn ?? live.first.id);
    }
  }

  /// 'gioca': the card must be the next number of its suit.
  String? _play(String playerId, String cardId) {
    final hand = hands[playerId];
    if (hand == null) return 'Non hai carte in mano';
    final card = _findIn(hand, cardId);
    if (card == null) return 'Carta non in mano';
    hand.remove(card);
    final current = played[card.suit] ?? 0;
    if (card.value == current + 1) {
      played[card.suit] = card.value;
      lastMove = {
        'by': playerId,
        'tipo': 'gioca',
        'ok': true,
        'carta': card.id,
        'seme': card.suit,
        'numero': card.value,
        'info': info,
      };
    } else {
      strikes++;
      discards.add({
        'id': card.id,
        'by': playerId,
        'seme': card.suit,
        'numero': card.value,
        'motivo': 'sbagliata',
      });
      mistakes.add({'by': playerId, 'seme': card.suit, 'numero': card.value});
      lastMove = {
        'by': playerId,
        'tipo': 'gioca',
        'ok': false,
        'carta': card.id,
        'seme': card.suit,
        'numero': card.value,
        'info': info,
      };
      if (strikes >= maxStrikes) {
        _finish(defeated: true);
        return null;
      }
    }
    _draw(playerId);
    _endTurn();
    return null;
  }

  /// 'scarta': throw a card away and win back one info token.
  String? _discard(String playerId, String cardId) {
    final hand = hands[playerId];
    if (hand == null) return 'Non hai carte in mano';
    final card = _findIn(hand, cardId);
    if (card == null) return 'Carta non in mano';
    hand.remove(card);
    discards.add({
      'id': card.id,
      'by': playerId,
      'seme': card.suit,
      'numero': card.value,
      'motivo': 'scarto',
    });
    if (info < maxInfo) info++;
    lastMove = {
      'by': playerId,
      'tipo': 'scarta',
      'ok': true,
      'carta': card.id,
      'seme': card.suit,
      'numero': card.value,
      'info': info,
    };
    _draw(playerId);
    _endTurn();
    return null;
  }

  /// 'indizio': spend an info token to mark a colour or a number in somebody
  /// else's hand. The marks are public: every phone sees who knows what.
  String? _clue(String playerId, Map<String, dynamic> args) {
    if (info <= 0) return 'Non hai più segnalini indizio';
    final target = '${args['bersaglio']}';
    if (target == playerId) return 'Non puoi dare un indizio a te stesso';
    final ts = seat(target);
    if (ts == null) return 'Giocatore non trovato';
    if (ts.out) return 'Quel giocatore non sta più giocando';
    final hand = hands[target];
    if (hand == null) return 'Giocatore non trovato';
    final tipo = '${args['tipo']}';
    if (tipo != 'colore' && tipo != 'numero') return 'Tipo di indizio non valido';

    final List<HanabiCard> matching;
    Object? valore;
    if (tipo == 'colore') {
      final colore = '${args['valore']}';
      if (!hanabiSuits.contains(colore)) return 'Colore non valido';
      valore = colore;
      matching = hand.where((c) => c.suit == colore).toList();
    } else {
      final numero = _asInt(args['valore']);
      if (numero == null || numero < 1 || numero > 5) return 'Numero non valido';
      valore = numero;
      matching = hand.where((c) => c.value == numero).toList();
    }
    if (matching.isEmpty) {
      return 'Nessuna carta corrisponde a questo indizio';
    }
    for (final c in matching) {
      final m = marks.putIfAbsent(c.id, () => <String, dynamic>{});
      if (tipo == 'colore') {
        m['colore'] = valore;
      } else {
        m['numero'] = valore;
      }
    }
    info--;
    lastMove = {
      'by': playerId,
      'tipo': 'indizio',
      'ok': true,
      'bersaglio': target,
      'tipoIndizio': tipo,
      'valore': valore,
      'carte': matching.map((c) => c.id).toList(growable: false),
      'info': info,
    };
    _endTurn();
    return null;
  }

  // -------------------------------------------------------------- internals ---

  /// A clue number must be a whole number: a fractional value is not silently
  /// truncated, it is refused.
  int? _asInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  HanabiCard? _findIn(List<HanabiCard> hand, String cardId) {
    for (final c in hand) {
      if (c.id == cardId) return c;
    }
    return null;
  }

  void _draw(String playerId) {
    if (deck.isEmpty) return;
    final card = deck.removeLast();
    hands.putIfAbsent(playerId, () => <HanabiCard>[]).add(card);
  }

  /// Close the current turn: handle the last round of the deck and pass the
  /// hand over to the next seat.
  void _endTurn() {
    final live = seats.where((s) => !s.out).toList(growable: false);
    if (live.isEmpty) {
      _finish(defeated: false);
      return;
    }
    if (endgameTurns == null) {
      if (deck.isEmpty) {
        // Whoever drew the last card has just finished their turn: everybody
        // else gets exactly one more.
        endgameTurns = live.length - 1;
        if (endgameTurns! <= 0) {
          _finish(defeated: false);
          return;
        }
      }
    } else {
      endgameTurns = endgameTurns! - 1;
      if (endgameTurns! <= 0) {
        _finish(defeated: false);
        return;
      }
    }
    turn = _nextSeat(turn ?? live.first.id);
  }

  String _nextSeat(String id) {
    final list = seats.where((s) => !s.out).toList(growable: false);
    if (list.isEmpty) return id;
    final all = seats;
    var i = all.indexWhere((s) => s.id == id);
    if (i < 0) return list.first.id;
    for (var step = 1; step <= all.length; step++) {
      final cand = all[(i + step) % all.length];
      if (!cand.out) return cand.id;
    }
    return id;
  }

  void _finish({required bool defeated}) {
    phase = PartyPhase.over;
    sub = 'over';
    turn = null;
    endgameTurns = 0;
    final finalScore = score;
    result = {
      'score': finalScore,
      'maxScore': maxScore,
      'perfect': finalScore >= maxScore,
      'defeated': defeated,
      'strikes': strikes,
      'mistakes': mistakes
          .map((m) => {'by': m['by'], 'seme': m['seme'], 'numero': m['numero']})
          .toList(growable: false),
    };
  }

  // ----------------------------------------------------------------- views ---

  @override
  Map<String, dynamic> publicView() {
    final sizes = <String, int>{};
    for (final s in seats) {
      sizes[s.id] = handOf(s.id).length;
    }
    final piles = <Map<String, dynamic>>[];
    for (final s in hanabiSuits) {
      final top = played[s] ?? 0;
      piles.add({
        'seme': s,
        'top': top,
        'carte': [for (var v = 1; v <= top; v++) v],
      });
    }
    final publicMarks = <String, Map<String, dynamic>>{};
    marks.forEach((id, m) {
      publicMarks[id] = Map<String, dynamic>.from(m);
    });
    return {
      'sub': sub,
      'turn': turn,
      'deck': deck.length,
      'discardCount': discards.length,
      'info': info,
      'maxInfo': maxInfo,
      'strikes': strikes,
      'maxStrikes': maxStrikes,
      'score': score,
      'maxScore': maxScore,
      'suits': hanabiSuits,
      'played': Map<String, int>.from(played),
      'piles': piles,
      'handSizes': sizes,
      'marks': publicMarks,
      'discards': discards
          .map((d) => {
                'id': d['id'],
                'by': d['by'],
                'seme': d['seme'],
                'numero': d['numero'],
                'motivo': d['motivo'],
              })
          .toList(growable: false),
      'mistakes': mistakes
          .map((m) => {'by': m['by'], 'seme': m['seme'], 'numero': m['numero']})
          .toList(growable: false),
      'lastMove': lastMove,
      'endgameTurns': endgameTurns,
      'result': result,
      'players': [
        for (final s in seats)
          {
            'id': s.id,
            'name': s.name,
            'connected': s.connected,
            'cards': handOf(s.id).length,
          }
      ],
    };
  }

  /// What only [playerId] may see: the hands of *everybody else*. Never their
  /// own cards — that is the whole game.
  @override
  Map<String, dynamic> privateView(String playerId) {
    final others = <String, dynamic>{};
    for (final s in seats) {
      if (s.id == playerId) continue;
      others[s.id] = handOf(s.id).map((c) => c.toJson()).toList(growable: false);
    }
    final mine = handOf(playerId)
        .map((c) => {'id': c.id})
        .toList(growable: false);
    return {
      'mine': mine,
      'hands': others,
    };
  }
}
