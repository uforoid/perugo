import 'dart:math';

import 'package:party_engine/party_engine.dart';

/// One of a player's four coasters.
class Disc {
  Disc({required this.id, required this.owner, required this.face});

  final String id;
  final String owner;

  /// 'flower' or 'skull'.
  final String face;

  bool revealed = false;

  bool get isSkull => face == 'skull';
}

/// Skull & Roses — bluffing and bidding on a pile of face-down coasters.
///
/// A round: everybody places coasters face down, one per turn; on your turn you
/// may instead open a bid. The highest bidder must then flip exactly that many
/// flowers, starting with one of their own, without ever hitting a skull.
/// Two rounds won take the game.
class SkullGame extends PartyGame {
  SkullGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'skull', seats: seats, rng: rng);

  /// Sub-phase of the match: placing, bidding, flipping, discarding, roundOver.
  String sub = 'placing';

  int round = 0;
  String? starter;
  String? turn;
  String? bidder;
  int bid = 0;
  final Set<String> passed = {};
  final List<Disc> pile = [];
  int flipped = 0;

  /// Per-player discs that are still in the game.
  final Map<String, List<Disc>> discs = {};

  /// Outcome of the last finished round, for the result banner.
  Map<String, dynamic>? lastResult;

  static const int pointsToWin = 2;

  @override
  String get title => 'Skull & Roses';

  @override
  int get minPlayers => 3;

  @override
  int get maxPlayers => 6;

  @override
  String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  int get tableCount => pile.length;

  // ------------------------------------------------------------------ deal ---

  @override
  void deal() {
    phase = PartyPhase.playing;
    sub = 'placing';
    round = 1;
    pile.clear();
    passed.clear();
    bidder = null;
    bid = 0;
    flipped = 0;
    lastResult = null;
    discs.clear();
    for (final s in seats) {
      s.out = false;
      s.score = 0;
      final hand = <Disc>[
        Disc(id: '${s.id}:f1', owner: s.id, face: 'flower'),
        Disc(id: '${s.id}:f2', owner: s.id, face: 'flower'),
        Disc(id: '${s.id}:f3', owner: s.id, face: 'flower'),
        Disc(id: '${s.id}:s1', owner: s.id, face: 'skull'),
      ];
      discs[s.id] = hand;
    }
    starter = seats.first.id;
    turn = starter;
  }

  // ---------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    switch (name) {
      case 'place':
        return _place(playerId, '${args['id']}');
      case 'bid':
        return _bid(playerId, args['qty']);
      case 'pass':
        return _pass(playerId);
      case 'flip':
        return _flip(playerId, '${args['id']}');
      case 'discard':
        return _discard(playerId, '${args['id']}');
      case 'next':
        return _next();
      default:
        return 'Azione sconosciuta';
    }
  }

  String? _place(String playerId, String discId) {
    if (sub != 'placing') return 'Non è il momento di posare';
    if (playerId != turn) return 'Non è il tuo turno';
    final mine = discs[playerId] ?? const <Disc>[];
    final disc = _find(mine, discId);
    if (disc == null) return 'Disco non disponibile';
    if (pile.contains(disc)) return 'Questo disco è già sul tavolo';
    pile.add(disc);
    _advancePlacement();
    return null;
  }

  String? _bid(String playerId, dynamic rawQty) {
    final qty = rawQty is int ? rawQty : int.tryParse('$rawQty');
    if (qty == null) return 'Offerta non valida';
    if (sub != 'placing' && sub != 'bidding') return 'Non è il momento di offrire';
    if (playerId != turn) return 'Non è il tuo turno';
    if (qty < 1) return 'Devi offrire almeno 1';
    final onTable = pile.where((d) => d.owner == playerId).length;
    if (onTable == 0) return 'Devi prima posare un disco';
    if (qty > tableCount) return 'Ci sono solo $tableCount dischi sul tavolo';
    if (qty <= bid) return 'Devi offrire più di $bid';
    bid = qty;
    bidder = playerId;
    // A player who passed is out of this round for good: only an opening bid
    // (nobody has bid yet) resets the pass list.
    if (sub == 'placing') passed.clear();
    sub = 'bidding';
    turn = _nextSeat(playerId);
    // Nobody else can raise: go straight to the flips.
    if (!_someoneCanRaise(playerId)) {
      sub = 'flipping';
      turn = playerId;
    }
    return null;
  }

  String? _pass(String playerId) {
    if (sub != 'bidding') return 'Non c\'è un\'offerta da passare';
    if (playerId != turn) return 'Non è il tuo turno';
    passed.add(playerId);
    if (!_someoneCanRaise(bidder)) {
      sub = 'flipping';
      turn = bidder;
      return null;
    }
    turn = _nextSeat(playerId);
    return null;
  }

  bool _someoneCanRaise(String? except) {
    if (bid >= tableCount) return false;
    for (final s in active) {
      if (s.id == except || s.id == bidder) continue;
      if (passed.contains(s.id)) continue;
      if (pile.any((d) => d.owner == s.id)) return true;
    }
    return false;
  }

  String? _flip(String playerId, String discId) {
    if (sub != 'flipping') return 'Non è il momento di scoprire';
    if (playerId != bidder) return 'Solo chi ha offerto può scoprire';
    final disc = _find(pile, discId);
    if (disc == null) return 'Disco non trovato sul tavolo';
    if (disc.revealed) return 'Disco già scoperto';
    // The first coaster must be one of your own: it is your bluff on the line.
    if (flipped == 0 && disc.owner != playerId) {
      if (pile.any((d) => d.owner == playerId && !d.revealed)) {
        return 'Devi iniziare da un tuo disco';
      }
    }
    disc.revealed = true;
    if (disc.isSkull) {
      // Bluff called: the bidder loses a coaster of their choice.
      lastResult = {
        'winner': null,
        'failed': true,
        'by': playerId,
        'bid': bid,
        'revealed': flipped,
        'skull': disc.owner,
        'round': round,
      };
      sub = 'discarding';
      turn = playerId;
      return null;
    }
    flipped++;
    if (flipped >= bid) {
      _seatPoint(playerId);
      lastResult = {
        'winner': playerId,
        'failed': false,
        'bid': bid,
        'revealed': flipped,
        'round': round,
      };
      _endRound(winner: playerId);
    }
    return null;
  }

  String? _discard(String playerId, String discId) {
    if (sub != 'discarding') return 'Non c\'è nulla da scartare';
    if (playerId != bidder) return 'Solo chi ha fallito scarta un disco';
    final list = discs[playerId] ?? [];
    final disc = _find(list, discId);
    if (disc == null) return 'Disco non trovato';
    list.remove(disc);
    pile.remove(disc);
    if (list.isEmpty) {
      final s = seat(playerId);
      if (s != null) s.out = true;
    }
    _endRound(winner: null);
    return null;
  }

  String? _next() {
    if (sub != 'roundOver') return 'Il round non è finito';
    if (phase == PartyPhase.over) return null;
    _startRound();
    return null;
  }

  // ------------------------------------------------------------- internals ---

  void _seatPoint(String playerId) {
    final s = seat(playerId);
    if (s != null) s.score++;
  }

  void _advancePlacement() {
    turn = _nextSeat(turn!);
    // Skip seats that cannot act any more.
    var guard = 0;
    while (guard++ < seats.length * 2) {
      final s = seat(turn!);
      if (s == null || s.out) {
        turn = _nextSeat(turn!);
        continue;
      }
      final mine = discs[s.id] ?? const <Disc>[];
      final inHand = mine.where((d) => !pile.contains(d)).length;
      final onTable = mine.length - inHand;
      // Nothing left to place and nothing on the table: nothing to do.
      if (inHand == 0 && onTable == 0) {
        turn = _nextSeat(turn!);
        continue;
      }
      break;
    }
  }

  /// Everyone out of coasters on the table and nothing more to place would
  /// deadlock the round: force a bid by skipping to a seat that can act.
  String _nextSeat(String id) {
    final live = seats.where((s) => !s.out).toList(growable: false);
    if (live.isEmpty) return id;
    final list = seats;
    var i = list.indexWhere((s) => s.id == id);
    for (var step = 1; step <= list.length; step++) {
      final cand = list[(i + step) % list.length];
      if (!cand.out) return cand.id;
    }
    return id;
  }

  Disc? _find(List<Disc> list, String id) {
    for (final d in list) {
      if (d.id == id) return d;
    }
    return null;
  }

  void _endRound({required String? winner}) {
    if (winner != null) {
      final s = seat(winner);
      if (s != null && s.score >= pointsToWin) {
        phase = PartyPhase.over;
        sub = 'over';
        turn = null;
        return;
      }
    }
    // Only one player with coasters left: nobody can challenge them any more.
    final alive = active.where((s) => (discs[s.id] ?? const []).isNotEmpty);
    if (alive.length <= 1 && seats.length > 1) {
      final last = seat(alive.isEmpty ? seats.first.id : alive.first.id);
      if (last != null && !last.out) {
        last.score = pointsToWin;
        phase = PartyPhase.over;
        sub = 'over';
        turn = null;
        return;
      }
    }
    sub = 'roundOver';
    turn = null;
  }

  void _startRound() {
    round++;
    pile.clear();
    passed.clear();
    bidder = null;
    bid = 0;
    flipped = 0;
    sub = 'placing';
    final prev = lastResult;
    final winnerId = prev?['winner'] as String?;
    final failedBy =
        (prev != null && prev['failed'] == true) ? prev['by'] as String? : null;
    if (winnerId != null && seat(winnerId) != null && !(seat(winnerId)!.out)) {
      starter = winnerId;
    } else if (failedBy != null) {
      starter = _nextSeat(failedBy);
    } else {
      starter = starter ?? seats.first.id;
    }
    turn = starter;
    _resetReveals();
  }

  void _resetReveals() {
    for (final list in discs.values) {
      for (final d in list) {
        d.revealed = false;
      }
    }
  }

  // ----------------------------------------------------------------- views ---

  @override
  Map<String, dynamic> publicView() {
    final list = seats.map((s) {
      final mine = discs[s.id] ?? const <Disc>[];
      final onTable = mine.where((d) => pile.contains(d)).length;
      return {
        'id': s.id,
        'name': s.name,
        'connected': s.connected,
        'out': s.out,
        'points': s.score,
        'onTable': onTable,
        'inHand': mine.length - onTable,
        'lost': 4 - mine.length,
      };
    }).toList(growable: false);

    return {
      'round': round,
      'starter': starter,
      'turn': turn,
      'bidder': bidder,
      'bid': bid,
      'passed': passed.toList(growable: false),
      'flipped': flipped,
      'tableCount': tableCount,
      'pointsToWin': pointsToWin,
      'pile': [
        for (final d in pile)
          {
            'id': d.id,
            'owner': d.owner,
            'revealed': d.revealed,
            if (d.revealed) 'face': d.face,
          }
      ],
      'lastResult': lastResult,
      'players': list,
    };
  }

  @override
  Map<String, dynamic> privateView(String playerId) {
    final mine = discs[playerId] ?? const <Disc>[];
    return {
      'discs': [
        for (final d in mine)
          {
            'id': d.id,
            'face': d.face,
            'onTable': pile.contains(d),
            'revealed': d.revealed,
          }
      ],
    };
  }
}
