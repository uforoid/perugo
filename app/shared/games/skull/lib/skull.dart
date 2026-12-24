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
    if (seats.isEmpty) {
      // Nothing to deal: stay in the lobby instead of throwing.
      phase = PartyPhase.lobby;
      sub = 'placing';
      round = 0;
      pile.clear();
      passed.clear();
      bidder = null;
      bid = 0;
      flipped = 0;
      lastResult = null;
      discs.clear();
      starter = null;
      turn = null;
      return;
    }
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
    // Coaster ids are opaque: a counter handed out after the shuffle, so no id
    // ever tells a skull from a flower to anybody reading the public view.
    final fresh = <Disc>[];
    for (final s in seats) {
      s.out = false;
      s.score = 0;
      fresh
        ..add(Disc(id: '', owner: s.id, face: 'flower'))
        ..add(Disc(id: '', owner: s.id, face: 'flower'))
        ..add(Disc(id: '', owner: s.id, face: 'flower'))
        ..add(Disc(id: '', owner: s.id, face: 'skull'));
    }
    fresh.shuffle(rng);
    for (var i = 0; i < fresh.length; i++) {
      final d = fresh[i];
      discs
          .putIfAbsent(d.owner, () => <Disc>[])
          .add(Disc(id: 'd$i', owner: d.owner, face: d.face));
    }
    starter = seats.first.id;
    turn = starter;
  }

  // ---------------------------------------------------------------- intents ---

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase == PartyPhase.lobby) return 'La partita non è ancora iniziata';
    if (phase == PartyPhase.over) return 'La partita è finita';
    final mine = seat(playerId);
    if (mine == null) return 'Giocatore sconosciuto';
    if (mine.out) return 'Non stai più giocando';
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
    if (passed.contains(playerId)) {
      return 'Hai già passato: non puoi offrire in questo giro';
    }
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
    // The turn goes to the next seat that is neither gone nor already passed.
    turn = _nextOpenSeat(playerId) ?? playerId;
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
    if (bidder == null || !_someoneCanRaise(bidder)) {
      if (bidder == null) {
        _endRound(winner: null);
        return null;
      }
      sub = 'flipping';
      turn = bidder;
      return null;
    }
    turn = _nextOpenSeat(playerId, exclude: {if (bidder != null) bidder!}) ??
        bidder ??
        playerId;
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

  /// The grace period is over: this seat is gone for good. Fold it and repair
  /// the round so the seats that are still here always have a legal move.
  @override
  void eliminate(String playerId) {
    super.eliminate(playerId);
    if (phase != PartyPhase.playing) return;
    if (sub == 'over' || sub == 'roundOver') return;
    final live = active;
    if (live.length <= 1) {
      // Nobody left to challenge the last player at the table.
      if (live.length == 1) live.first.score = pointsToWin;
      phase = PartyPhase.over;
      sub = 'over';
      turn = null;
      bidder = null;
      return;
    }
    switch (sub) {
      case 'placing':
        if (_isOut(turn)) turn = _nextSeat(turn ?? playerId);
        _skipUnplayable();
        break;
      case 'bidding':
        if (bidder == null || _isOut(bidder)) {
          // The bidder is gone: the bid is cancelled and everybody still at
          // the table may place again (or open a new bid).
          bid = 0;
          bidder = null;
          flipped = 0;
          passed.clear();
          sub = 'placing';
          turn = _nextSeat(playerId);
          _skipUnplayable();
          break;
        }
        if (_isOut(turn)) {
          turn = _nextOpenSeat(turn ?? playerId, exclude: {bidder!}) ?? bidder;
        }
        if (!_someoneCanRaise(bidder)) {
          sub = 'flipping';
          turn = bidder;
        }
        break;
      case 'flipping':
        if (bidder == null || _isOut(bidder)) {
          // Whoever is gone cannot flip: hand the bid to the next live seat.
          final next = _nextSeat(bidder ?? playerId);
          if (_isOut(next)) {
            _endRound(winner: null);
          } else {
            bidder = next;
            turn = next;
          }
        }
        break;
      case 'discarding':
        if (bidder == null || _isOut(bidder)) _endRound(winner: null);
        break;
      default:
        break;
    }
  }

  // ------------------------------------------------------------- internals ---

  void _seatPoint(String playerId) {
    final s = seat(playerId);
    if (s != null) s.score++;
  }

  void _advancePlacement() {
    turn = _nextSeat(turn!);
    // Skip seats that cannot act any more.
    _skipUnplayable();
  }

  /// Step over seats that cannot act any more (eliminated ones).
  void _skipUnplayable() {
    if (seats.isEmpty) return;
    var guard = 0;
    while (guard++ < seats.length * 2) {
      final id = turn;
      final s = id == null ? null : seat(id);
      if (s == null || s.out) {
        turn = _nextSeat(id ?? seats.first.id);
        continue;
      }
      final mine = discs[s.id] ?? const <Disc>[];
      final inHand = mine.where((d) => !pile.contains(d)).length;
      final onTable = mine.length - inHand;
      // Nothing left to place and nothing on the table: nothing to do.
      if (inHand == 0 && onTable == 0) {
        turn = _nextSeat(s.id);
        continue;
      }
      break;
    }
  }

  /// The next seat after [from] that is still at the table, neither out nor
  /// already out of the bidding round, skipping [exclude].
  String? _nextOpenSeat(String from, {Set<String> exclude = const {}}) {
    if (seats.isEmpty) return null;
    var i = seats.indexWhere((s) => s.id == from);
    if (i < 0) i = seats.length - 1;
    for (var step = 1; step <= seats.length; step++) {
      final cand = seats[(i + step) % seats.length];
      if (cand.out) continue;
      if (passed.contains(cand.id)) continue;
      if (exclude.contains(cand.id)) continue;
      return cand.id;
    }
    return null;
  }

  bool _isOut(String? id) {
    final s = id == null ? null : seat(id);
    return s == null || s.out;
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
    if (seats.isEmpty) return;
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
