import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// One Love Letter card: Italian name, value and the effect a player reads on
/// the card itself.
class LoveCard {
  const LoveCard({
    required this.nome,
    required this.valore,
    required this.effetto,
  });

  /// Card name as it travels over the wire ('guardia', 're'…).
  final String nome;

  /// 1–8, used by the Barone and by the end-of-deck comparison.
  final int valore;

  /// Italian one-liner shown under the card in the app.
  final String effetto;
}

/// Every card of the 16-card deck, keyed by name.
const Map<String, LoveCard> loveCards = {
  'guardia': LoveCard(
    nome: 'guardia',
    valore: 1,
    effetto: 'Scegli un giocatore e nomina una carta (non la Guardia): '
        'se ce l\'ha in mano, è fuori dal round.',
  ),
  'sacerdote': LoveCard(
    nome: 'sacerdote',
    valore: 2,
    effetto: 'Guarda in segreto la mano di un altro giocatore. Solo tu vedi '
        'la carta.',
  ),
  'barone': LoveCard(
    nome: 'barone',
    valore: 3,
    effetto: 'Confronta la tua mano con quella di un altro giocatore: chi ha '
        'il valore più basso è fuori. In caso di parità non succede nulla.',
  ),
  'ancella': LoveCard(
    nome: 'ancella',
    valore: 4,
    effetto: 'Sei protetto: nessuno può sceglierti come bersaglio fino al tuo '
        'prossimo turno.',
  ),
  'principe': LoveCard(
    nome: 'principe',
    valore: 5,
    effetto: 'Scegli un giocatore (anche te stesso): scarta la sua mano e ne '
        'pesca una nuova. Se scarta la Principessa è fuori.',
  ),
  're': LoveCard(
    nome: 're',
    valore: 6,
    effetto: 'Scambia la tua mano con quella di un altro giocatore.',
  ),
  'contessa': LoveCard(
    nome: 'contessa',
    valore: 7,
    effetto: 'Non ha effetto, ma se hai in mano anche il Re o il Principe sei '
        'obbligato a giocare lei.',
  ),
  'principessa': LoveCard(
    nome: 'principessa',
    valore: 8,
    effetto: 'Non ha effetto: se la scarti sei fuori dal round.',
  ),
};

/// The 16 cards of a Love Letter deck, unshuffled.
List<String> loveDeck() => <String>[
      for (var i = 0; i < 5; i++) 'guardia',
      for (var i = 0; i < 2; i++) 'sacerdote',
      for (var i = 0; i < 2; i++) 'barone',
      for (var i = 0; i < 2; i++) 'ancella',
      for (var i = 0; i < 2; i++) 'principe',
      're',
      'contessa',
      'principessa',
    ];

/// Value of a card by name (0 for an unknown name).
int loveValue(String nome) => loveCards[nome]?.valore ?? 0;

/// Love Letter — corteggiare la Principessa senza farsi scoprire.
///
/// A round: everybody holds one card; on your turn you draw a second card and
/// play one of the two, applying its effect. Last player left in the round, or
/// the highest card in hand when the deck runs out, takes a favore token.
/// First to 7 tokens (2 players) / 5 (3) / 4 (4) wins the match.
///
/// The public state machine (`sub`) is:
///   * `turn` — somebody must play a card
///   * `roundOver` — the round is decided, waiting for the `next` intent
///   * `over` — the match is decided, `publicView()['result']` holds the winner
class LoveLetterGame extends PartyGame {
  LoveLetterGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'loveletter', seats: seats, rng: rng);

  /// Sub-phase of the match: 'turn', 'roundOver', 'over'.
  String sub = 'turn';

  int round = 0;

  /// Favore tokens needed to win the match, fixed when the match starts.
  int target = 7;

  /// First player of the round.
  String? starter;

  /// Whose turn it is: they hold two cards and must play one.
  String? turn;

  /// Face-down draw pile (card names, last element is the top).
  List<String> deck = [];

  /// Cards removed face down at the start of the round (never revealed).
  final List<String> removed = [];

  /// Cards in hand, per seat. One card, two during your own turn.
  final Map<String, List<String>> hands = {};

  /// Public discard pile: {'carta', 'valore', 'by', 'motivo'}.
  final List<Map<String, dynamic>> discard = [];

  /// Seats protected by an Ancella until their next turn starts.
  final Set<String> protectedSeats = {};

  /// What a player saw with the Sacerdote: viewer -> {'bersaglio', 'carta'}.
  final Map<String, Map<String, dynamic>> peeks = {};

  /// Last public action, for the log in the UI.
  Map<String, dynamic>? action;

  /// Outcome of the last finished round.
  Map<String, dynamic>? lastResult;

  /// Winner of the match, set when `phase == PartyPhase.over`.
  Map<String, dynamic>? result;

  /// Winner of the last round: he starts the next one.
  String? roundWinner;

  @override
  String get title => 'Love Letter';

  @override
  int get minPlayers => 2;

  @override
  int get maxPlayers => 4;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    round = 0;
    target = seats.length <= 2 ? 7 : (seats.length == 3 ? 5 : 4);
    result = null;
    lastResult = null;
    roundWinner = null;
    action = null;
    for (final s in seats) {
      s.out = false;
      s.score = 0;
    }
    _startRound();
  }

  void _startRound() {
    round++;
    sub = 'turn';
    deck = loveDeck()..shuffle(rng);
    hands.clear();
    discard.clear();
    removed.clear();
    protectedSeats.clear();
    peeks.clear();
    action = null;
    lastResult = null;
    for (final s in seats) {
      s.out = false;
      hands[s.id] = <String>[];
    }
    // 2 players: three cards out of the round; 3 players: one; 4 players: none.
    final toRemove = seats.length <= 2 ? 3 : (seats.length == 3 ? 1 : 0);
    for (var i = 0; i < toRemove && deck.isNotEmpty; i++) {
      removed.add(deck.removeLast());
    }
    for (final s in seats) {
      if (deck.isNotEmpty) hands[s.id]!.add(deck.removeLast());
    }
    final prev = roundWinner;
    if (prev != null && seat(prev) != null) {
      starter = prev;
    } else {
      starter = seats.isEmpty ? null : seats.first.id;
    }
    turn = null;
    if (starter != null) _beginTurn(starter!);
  }

  /// Start the turn of [id]: the Ancella protection ends, then draw one card.
  void _beginTurn(String id) {
    turn = id;
    protectedSeats.remove(id);
    peeks.remove(id);
    if (deck.isEmpty) {
      _endRoundByDeck();
      return;
    }
    (hands[id] ??= <String>[]).add(deck.removeLast());
  }

  // ---------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out && name != 'next') return 'Sei fuori da questo round';
    switch (name) {
      case 'gioca':
        return _play(playerId, args);
      case 'next':
        return _next();
      default:
        return 'Azione sconosciuta';
    }
  }

  /// The grace period expired: the seat is gone for good. Its cards go face up
  /// on the table like any other elimination, and if it held the turn the turn
  /// moves on, so the round (and the match) can still finish.
  @override
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s == null) return;
    super.eliminate(playerId);
    if (phase != PartyPhase.playing) return;
    if (s.out && hands[playerId] != null) _eliminate(playerId, 'abbandono');
    if (sub != 'turn') return;
    _checkEnd();
    if (sub != 'turn') return;
    if (turn != null && !_isOut(turn!)) return;
    final next = turn == null
        ? (active.isEmpty ? null : active.first.id)
        : _nextActive(turn!);
    if (next == null) {
      _endRoundByDeck();
    } else {
      _beginTurn(next);
    }
  }

  bool _isOut(String id) {
    final s = seat(id);
    return s == null || s.out;
  }

  String? _next() {
    if (phase == PartyPhase.over) return 'La partita è finita';
    if (sub != 'roundOver') return 'Il round non è finito';
    _startRound();
    return null;
  }

  String? _play(String playerId, Map<String, dynamic> args) {
    if (sub != 'turn') return 'Non è il momento di giocare';
    if (playerId != turn) return 'Non è il tuo turno';
    final s = seat(playerId);
    if (s == null) return 'Giocatore sconosciuto';
    if (s.out) return 'Sei fuori da questo round';
    final hand = hands[playerId] ?? <String>[];
    if (hand.isEmpty) return 'Non hai carte in mano';

    final carta = _arg(args['carta']);
    if (carta == null || !loveCards.containsKey(carta)) return 'Carta non valida';
    if (!hand.contains(carta)) return 'Non hai questa carta in mano';

    // Contessa: together with Re or Principe she must be the one played.
    if (carta != 'contessa' &&
        hand.contains('contessa') &&
        (hand.contains('re') || hand.contains('principe'))) {
      return 'Con la Contessa in mano e Re o Principe devi giocare la Contessa';
    }

    final wantsTarget = carta == 'guardia' ||
        carta == 'sacerdote' ||
        carta == 'barone' ||
        carta == 'principe' ||
        carta == 're';
    String? target = _arg(args['bersaglio']);
    if (wantsTarget) {
      if (target == null) {
        // Nobody can be targeted (everybody else is protected): the card is
        // simply discarded without effect, otherwise the round would deadlock.
        if (_targetsFor(carta, playerId).isNotEmpty) return 'Scegli un bersaglio';
      } else {
        if (carta != 'principe' && target == playerId) {
          return 'Non puoi scegliere te stesso';
        }
        final ts = seat(target);
        if (ts == null) return 'Bersaglio non valido';
        if (ts.out) return 'Quel giocatore è già fuori dal round';
        if (protectedSeats.contains(target)) {
          return 'È protetto dall\'Ancella: scegli qualcun altro';
        }
      }
    } else {
      target = null;
    }

    String? nome = _arg(args['nome']);
    if (carta == 'guardia') {
      if (target == null) {
        nome = null;
      } else {
        if (nome == null || !loveCards.containsKey(nome)) {
          return 'Devi nominare una carta valida';
        }
        if (nome == 'guardia') return 'Non puoi nominare la Guardia';
      }
    } else {
      nome = null;
    }

    // ---------------------------------------------------------- esecuzione ---

    hand.remove(carta);
    discard.add({
      'carta': carta,
      'valore': loveValue(carta),
      'by': playerId,
      'motivo': 'giocata',
    });
    final esiti = <String>[];
    final mioNome = s.name;
    final tNome = target == null ? '' : (seat(target)?.name ?? 'Giocatore');

    switch (carta) {
      case 'guardia':
        if (target == null || nome == null) {
          esiti.add('Nessun bersaglio valido: la Guardia non ha effetto');
        } else if ((hands[target] ?? const <String>[]).contains(nome)) {
          esiti.add('$tNome aveva $nome: è fuori dal round');
          _eliminate(target, 'guardia');
        } else {
          esiti.add('$tNome non aveva $nome');
        }
        break;
      case 'sacerdote':
        if (target == null) {
          esiti.add('Nessun bersaglio valido: il Sacerdote non ha effetto');
        } else {
          final th = hands[target] ?? <String>[];
          if (th.isNotEmpty) {
            peeks[playerId] = {'bersaglio': target, 'carta': th.first};
          }
          esiti.add('$mioNome guarda in segreto la mano di $tNome');
        }
        break;
      case 'barone':
        if (target == null) {
          esiti.add('Nessun bersaglio valido: il Barone non ha effetto');
        } else {
          final mine = hand.isEmpty ? null : hand.first;
          final theirs = (hands[target] ?? const <String>[]).isEmpty
              ? null
              : hands[target]!.first;
          if (mine == null || theirs == null) {
            esiti.add('Il Barone non ha nessuno con cui confrontarsi');
          } else {
            // Both cards are shown at the table, as per the rules.
            hand.remove(mine);
            discard.add({
              'carta': mine,
              'valore': loveValue(mine),
              'by': playerId,
              'motivo': 'barone',
            });
            hands[target]!.remove(theirs);
            discard.add({
              'carta': theirs,
              'valore': loveValue(theirs),
              'by': target,
              'motivo': 'barone',
            });
            final mv = loveValue(mine);
            final tv = loveValue(theirs);
            if (mv > tv) {
              esiti.add('$mioNome ($mine, $mv) batte $tNome ($theirs, $tv): '
                  '$tNome è fuori');
              _eliminate(target, 'barone');
            } else if (tv > mv) {
              esiti.add('$tNome ($theirs, $tv) batte $mioNome ($mine, $mv): '
                  '$mioNome è fuori');
              _eliminate(playerId, 'barone');
            } else {
              esiti.add('Parità ($mv contro $mv): nessuno esce dal round');
            }
          }
        }
        break;
      case 'ancella':
        protectedSeats.add(playerId);
        esiti.add('$mioNome è protetto dall\'Ancella fino al prossimo turno');
        break;
      case 'principe':
        if (target == null) {
          esiti.add('Nessun bersaglio valido: il Principe non ha effetto');
        } else {
          final th = hands[target] ?? <String>[];
          final old = th.isEmpty ? null : th.removeAt(0);
          if (old == null) {
            esiti.add('$tNome non ha carte da scartare');
          } else {
            discard.add({
              'carta': old,
              'valore': loveValue(old),
              'by': target,
              'motivo': 'principe',
            });
            esiti.add('$tNome scarta $old');
            if (old == 'principessa') {
              esiti.add('Era la Principessa: $tNome è fuori dal round');
              _eliminate(target, 'principessa');
            } else if (deck.isNotEmpty) {
              th.add(deck.removeLast());
              esiti.add('$tNome pesca una carta nuova');
            } else {
              esiti.add('Il mazzo è finito: $tNome resta senza carta');
            }
          }
        }
        break;
      case 're':
        if (target == null) {
          esiti.add('Nessun bersaglio valido: il Re non ha effetto');
        } else {
          final th = hands[target] ??= <String>[];
          final mine = hand.isEmpty ? null : hand.removeAt(0);
          final theirs = th.isEmpty ? null : th.removeAt(0);
          if (mine != null) th.add(mine);
          if (theirs != null) hand.add(theirs);
          esiti.add('$mioNome e $tNome si scambiano la mano');
        }
        break;
      case 'contessa':
        esiti.add('La Contessa non ha effetto: serve solo a coprire Re e '
            'Principe');
        break;
      case 'principessa':
        esiti.add('$mioNome scarta la Principessa: è fuori dal round');
        _eliminate(playerId, 'principessa');
        break;
    }

    action = {
      'round': round,
      'by': playerId,
      'carta': carta,
      if (target != null) 'bersaglio': target,
      if (nome != null) 'nome': nome,
      'esito': esiti,
    };

    if (sub == 'turn') _checkEnd();
    if (sub == 'turn') {
      final next = _nextActive(playerId);
      if (next == null) {
        _endRoundByDeck();
      } else {
        _beginTurn(next);
      }
    }
    return null;
  }

  // ------------------------------------------------------------- internals ---

  String? _arg(dynamic v) {
    if (v == null) return null;
    final s = '$v'.trim();
    if (s.isEmpty || s == 'null') return null;
    return s;
  }

  /// Seats a card of this kind may target right now.
  List<String> _targetsFor(String carta, String playerId) {
    final self = carta == 'principe';
    return [
      for (final s in seats)
        if (!s.out)
          if (self || s.id != playerId)
            if (!protectedSeats.contains(s.id)) s.id,
    ];
  }

  /// Every legal play for [playerId] right now, ready for the UI and the bot:
  /// `{'carta', 'bersaglio'?, 'nome'?}`.
  List<Map<String, dynamic>> legalMoves(String playerId) {
    if (phase != PartyPhase.playing || sub != 'turn' || turn != playerId) {
      return const [];
    }
    final s = seat(playerId);
    if (s == null || s.out) return const [];
    final hand = hands[playerId] ?? const <String>[];
    final out = <Map<String, dynamic>>[];
    final mustContessa = hand.contains('contessa') &&
        (hand.contains('re') || hand.contains('principe'));
    final seen = <String>{};
    for (final c in hand) {
      if (mustContessa && c != 'contessa') continue;
      if (!seen.add(c)) continue;
      final needsTarget = c == 'guardia' ||
          c == 'sacerdote' ||
          c == 'barone' ||
          c == 'principe' ||
          c == 're';
      if (!needsTarget) {
        out.add({'carta': c});
        continue;
      }
      final targets = _targetsFor(c, playerId);
      if (targets.isEmpty) {
        out.add({'carta': c});
        continue;
      }
      for (final t in targets) {
        if (c == 'guardia') {
          for (final nome in loveCards.keys) {
            if (nome == 'guardia') continue;
            out.add({'carta': c, 'bersaglio': t, 'nome': nome});
          }
        } else {
          out.add({'carta': c, 'bersaglio': t});
        }
      }
    }
    return out;
  }

  String? _nextActive(String from) {
    final n = seats.length;
    if (n == 0) return null;
    var i = seats.indexWhere((s) => s.id == from);
    if (i < 0) i = n - 1;
    for (var step = 1; step <= n; step++) {
      final cand = seats[(i + step) % n];
      if (!cand.out) return cand.id;
    }
    return null;
  }

  List<String> _orderFrom(String? from) {
    if (seats.isEmpty) return const [];
    var i = seats.indexWhere((s) => s.id == from);
    if (i < 0) i = -1;
    return [for (var k = 1; k <= seats.length; k++) seats[(i + k) % seats.length].id];
  }

  /// Knocks [id] out of the round: their remaining card goes face up on the
  /// table, as the rules say.
  void _eliminate(String id, String motivo) {
    final s = seat(id);
    if (s == null) return;
    s.out = true;
    final h = hands[id];
    if (h != null) {
      for (final c in h) {
        discard.add({
          'carta': c,
          'valore': loveValue(c),
          'by': id,
          'motivo': motivo,
        });
      }
      h.clear();
    }
    protectedSeats.remove(id);
  }

  void _checkEnd() {
    final live = seats.where((s) => !s.out).toList(growable: false);
    if (live.length <= 1) {
      _endRound(
        winner: live.isEmpty ? null : live.first.id,
        motivo: 'unico',
      );
      return;
    }
    if (deck.isEmpty) _endRoundByDeck();
  }

  /// The deck is empty: the highest card in hand wins. Ties go to whoever
  /// discarded the most valuable card during the round, then to turn order.
  void _endRoundByDeck() {
    final live = seats.where((s) => !s.out).toList(growable: false);
    if (live.isEmpty) {
      _endRound(winner: null, motivo: 'carte');
      return;
    }
    int handValue(String id) {
      var v = 0;
      for (final c in hands[id] ?? const <String>[]) {
        v = max(v, loveValue(c));
      }
      return v;
    }

    int bestDiscard(String id) {
      var v = 0;
      for (final d in discard) {
        if (d['by'] == id) v = max(v, (d['valore'] as num?)?.toInt() ?? 0);
      }
      return v;
    }

    var best = <String>[];
    var bestV = -1;
    for (final s in live) {
      final v = handValue(s.id);
      if (v > bestV) {
        bestV = v;
        best = [s.id];
      } else if (v == bestV) {
        best.add(s.id);
      }
    }
    if (best.length > 1) {
      var bestD = -1;
      final tied = <String>[];
      for (final id in best) {
        final d = bestDiscard(id);
        if (d > bestD) {
          bestD = d;
          tied
            ..clear()
            ..add(id);
        } else if (d == bestD) {
          tied.add(id);
        }
      }
      best = tied;
    }
    var winner = best.first;
    if (best.length > 1) {
      for (final id in _orderFrom(starter)) {
        if (best.contains(id)) {
          winner = id;
          break;
        }
      }
    }
    _endRound(winner: winner, motivo: 'carte');
  }

  void _endRound({required String? winner, required String motivo}) {
    turn = null;
    roundWinner = winner;
    final w = winner == null ? null : seat(winner);
    lastResult = {
      'round': round,
      'winner': winner,
      'name': w?.name,
      'motivo': motivo,
      'valore': winner == null
          ? null
          : (hands[winner] ?? const <String>[])
              .map(loveValue)
              .fold<int>(0, max),
    };
    if (winner != null && w != null) {
      w.score++;
      if (w.score >= target) {
        phase = PartyPhase.over;
        sub = 'over';
        result = {
          'winner': winner,
          'name': w.name,
          'tokens': w.score,
        };
        return;
      }
    }
    sub = 'roundOver';
  }

  // ----------------------------------------------------------------- views ---

  static const Map<String, String> _motivi = {
    'giocata': 'giocata',
    'guardia': 'scoperta dalla Guardia',
    'barone': 'confronto del Barone',
    'principe': 'scartata dal Principe',
    'principessa': 'Principessa',
    'abbandono': 'abbandono',
  };

  @override
  Map<String, dynamic> publicView() {
    final players = seats.map((s) {
      return {
        'id': s.id,
        'name': s.name,
        'connected': s.connected,
        'out': s.out,
        'tokens': s.score,
        'protected': protectedSeats.contains(s.id),
        'handCount': (hands[s.id] ?? const <String>[]).length,
      };
    }).toList(growable: false);

    return {
      'round': round,
      'starter': starter,
      'turn': turn,
      'deckCount': deck.length,
      'removed': removed.length,
      'target': target,
      'protected': protectedSeats.toList(growable: false),
      'scarti': [
        for (final d in discard)
          {
            'carta': d['carta'],
            'valore': d['valore'],
            'by': d['by'],
            'motivo': d['motivo'],
            'motivoTesto': _motivi['${d['motivo']}'] ?? '${d['motivo']}',
          }
      ],
      'azione': action,
      'lastResult': lastResult,
      'result': result,
      'players': players,
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final hand = hands[playerId] ?? const <String>[];
    final peek = peeks[playerId];
    return {
      'mano': [
        for (final c in hand)
          {
            'carta': c,
            'valore': loveValue(c),
            'effetto': loveCards[c]?.effetto ?? '',
          }
      ],
      'sbirciata': peek == null
          ? null
          : {
              'bersaglio': peek['bersaglio'],
              'nome': seat('${peek['bersaglio']}')?.name,
              'carta': peek['carta'],
              'valore': loveValue('${peek['carta']}'),
              'effetto': loveCards['${peek['carta']}']?.effetto ?? '',
            },
      'giocate': legalMoves(playerId),
    };
  }
}
