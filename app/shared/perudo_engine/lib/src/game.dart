import 'dart:math';

import 'bid.dart';
import 'rules.dart';

enum Phase { lobby, bidding, reveal, gameOver }

enum RevealKind { dudo, calza }

class RevealResult {
  final RevealKind kind;
  final String? callerId;
  final String bidderId;
  final Bid bid;
  final Map<String, List<int>> dice;
  final int matching;

  /// For dudo: true if the bid was met. For calza: true if exact.
  final bool callerWins;
  final String? loserId;
  final String? gainerId;

  const RevealResult({
    required this.kind,
    required this.callerId,
    required this.bidderId,
    required this.bid,
    required this.dice,
    required this.matching,
    required this.callerWins,
    this.loserId,
    this.gainerId,
  });

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'callerId': callerId,
        'bidderId': bidderId,
        'bid': bid.toJson(),
        'dice': dice,
        'matching': matching,
        'callerWins': callerWins,
        'loserId': loserId,
        'gainerId': gainerId,
      };

  static RevealResult fromJson(Map<String, dynamic> j) => RevealResult(
        kind: RevealKind.values.firstWhere((e) => e.name == j['kind']),
        callerId: j['callerId'] as String?,
        bidderId: j['bidderId'] as String,
        bid: Bid.fromJson(Map<String, dynamic>.from(j['bid'] as Map)),
        dice: (j['dice'] as Map).map((k, v) =>
            MapEntry(k as String, (v as List).map((e) => e as int).toList())),
        matching: j['matching'] as int,
        callerWins: j['callerWins'] as bool,
        loserId: j['loserId'] as String?,
        gainerId: j['gainerId'] as String?,
      );
}

/// Authoritative game state. The host owns one instance; clients receive
/// redacted copies through [toViewFor].
class PerudoGame {
  final List<RulePlayer> players;
  final int startingDice;

  Phase phase;
  int roundNumber;
  int? starterIndex;
  int? turnIndex;
  Bid? lastBid;
  String? lastBidderId;
  Map<String, List<int>> dice;
  RevealResult? reveal;
  bool palificoRound;
  String? palificoPlayerId;
  String? winnerId;
  String? lastRoundLoserId;

  PerudoGame({
    List<RulePlayer>? players,
    this.startingDice = PerudoRules.startingDice,
    this.phase = Phase.lobby,
    this.roundNumber = 0,
    this.starterIndex,
    this.turnIndex,
    this.lastBid,
    this.lastBidderId,
    Map<String, List<int>>? dice,
    this.reveal,
    this.palificoRound = false,
    this.palificoPlayerId,
    this.winnerId,
    this.lastRoundLoserId,
  })  : players = List<RulePlayer>.of(players ?? const []),
        dice = dice ?? {};

  // ---------------------------------------------------------------- lobby ---

  List<RulePlayer> get alivePlayers =>
      players.where((p) => p.dice > 0).toList(growable: false);

  bool get canStart => players.length >= PerudoRules.minPlayers;

  bool addPlayer(String id, String name) {
    if (phase != Phase.lobby) return false;
    if (players.length >= PerudoRules.maxPlayers) return false;
    if (players.any((p) => p.id == id)) return false;
    players.add(RulePlayer(
      id: id,
      name: name,
      dice: startingDice,
      palifico: false,
      palificoUsed: false,
    ));
    return true;
  }

  /// Removes a player (lobby) or eliminates them from a running match.
  bool removePlayer(String id) {
    if (phase == Phase.lobby) {
      final i = players.indexWhere((p) => p.id == id);
      if (i < 0) return false;
      players.removeAt(i);
      return true;
    }
    return eliminatePlayer(id);
  }

  /// The phone went offline. The seat and the dice are kept for a grace period
  /// so the player can rejoin; [eliminatePlayer] is called when it expires.
  bool disconnectPlayer(String id) {
    final i = players.indexWhere((p) => p.id == id);
    if (i < 0) return false;
    if (phase == Phase.lobby) return removePlayer(id);
    players[i] = players[i].copyWith(connected: false);
    // Never let the table wait for an offline player: pass the turn on.
    if (phase == Phase.bidding && currentPlayer?.id == id) {
      turnIndex = _nextPlayableIndex(i, includeSelf: false);
    }
    notifyIfNeeded();
    return true;
  }

  /// The phone came back within the grace period.
  bool reconnectPlayer(String id) {
    final i = players.indexWhere((p) => p.id == id);
    if (i < 0) return false;
    if (players[i].dice <= 0) return false;
    players[i] = players[i].copyWith(connected: true);
    return true;
  }

  /// Grace period expired: the player is out of the match, dice removed.
  bool eliminatePlayer(String id) {
    final i = players.indexWhere((p) => p.id == id);
    if (i < 0) return false;
    if (phase == Phase.lobby) {
      players.removeAt(i);
      return true;
    }
    players[i] = players[i].copyWith(dice: 0, palifico: false, connected: true);
    dice.remove(id);
    if (phase == Phase.bidding || phase == Phase.reveal) {
      _checkGameOverOrAdvance();
    }
    return true;
  }

  /// Removes a player from the table entirely, whatever the phase.
  /// Used to drop phones that are gone for good (no socket, cannot rejoin).
  bool kickPlayer(String id) {
    final i = players.indexWhere((p) => p.id == id);
    if (i < 0) return false;
    players.removeAt(i);
    dice.remove(id);
    if (turnIndex != null && turnIndex! >= players.length) turnIndex = 0;
    if (starterIndex != null && starterIndex! >= players.length) {
      starterIndex = 0;
    }
    return true;
  }

  /// Hook so the host can react (broadcast) when the turn was passed on.
  void Function()? onStateDirty;

  void notifyIfNeeded() => onStateDirty?.call();

  // ----------------------------------------------------------------- game ---

  /// Starts the match: rolls the first round.
  void startGame(Random rng) {
    if (!canStart) return;
    for (var i = 0; i < players.length; i++) {
      players[i] = players[i]
          .copyWith(dice: startingDice, palifico: false, palificoUsed: false);
    }
    roundNumber = 0;
    winnerId = null;
    palificoRound = false;
    palificoPlayerId = null;
    // Highest opening roll starts the bidding.
    var best = -1;
    var bestIdx = 0;
    for (var i = 0; i < players.length; i++) {
      final roll = rng.nextInt(6) + 1;
      if (roll > best) {
        best = roll;
        bestIdx = i;
      }
    }
    _startRound(rng, starterIdx: bestIdx);
  }

  void _startRound(Random rng, {int? starterIdx}) {
    roundNumber++;
    lastBid = null;
    lastBidderId = null;
    reveal = null;
    dice = {};
    for (final p in players) {
      if (p.dice > 0) {
        dice[p.id] = List<int>.generate(p.dice, (_) => rng.nextInt(6) + 1);
      }
    }
    // Resolve palifico round for this round.
    final palPlayers = players.where((p) => p.palifico && p.dice > 0).toList();
    if (palPlayers.length == 1 && alivePlayers.length > 2) {
      palificoRound = true;
      palificoPlayerId = palPlayers.first.id;
      starterIdx = players.indexWhere((p) => p.id == palificoPlayerId);
      // The palifico marker covers only the round that just started.
      final pj = players.indexWhere((p) => p.id == palificoPlayerId);
      players[pj] = players[pj].copyWith(palifico: false, palificoUsed: true);
    } else {
      palificoRound = false;
      palificoPlayerId = null;
      for (final p in palPlayers) {
        final pj = players.indexWhere((x) => x.id == p.id);
        players[pj] = players[pj].copyWith(palifico: false, palificoUsed: true);
      }
    }
    var start = starterIdx ?? _firstAliveFrom(0);
    // The nominal starter may be offline: never open a round on a dead socket.
    if (!players[start].playable) {
      start = _firstAliveFrom(start + 1);
    }
    starterIndex = start;
    turnIndex = start;
    phase = Phase.bidding;
  }

  /// Next round after a reveal: the player who lost a die starts. If they were
  /// eliminated, the next alive player to their left starts.
  void nextRound(Random rng) {
    if (phase != Phase.reveal) return;
    if (alivePlayers.length <= 1) {
      winnerId = alivePlayers.isEmpty ? null : alivePlayers.first.id;
      phase = Phase.gameOver;
      return;
    }
    final loser = reveal?.loserId;
    int? starter;
    if (loser != null) {
      final li = players.indexWhere((p) => p.id == loser);
      if (li >= 0) {
        starter = players[li].dice > 0 ? li : _firstAliveFrom(li + 1);
      }
    }
    if (starter == null && reveal?.kind == RevealKind.calza) {
      // Successful calza: nobody lost a die, the round restarts from the
      // player who called it.
      final ci = players.indexWhere((p) => p.id == reveal!.callerId);
      if (ci >= 0) starter = ci;
    }
    _startRound(rng, starterIdx: starter ?? starterIndex);
  }

  int _firstAliveFrom(int idx) {
    final n = players.length;
    // Prefer an online player; fall back to an offline one with dice so the
    // game never loses its turn holder.
    for (var k = 0; k < n; k++) {
      final i = (idx + k) % n;
      if (players[i].playable) return i;
    }
    for (var k = 0; k < n; k++) {
      final i = (idx + k) % n;
      if (players[i].dice > 0) return i;
    }
    return idx % n;
  }

  /// Next player with dice that is also online.
  int _nextPlayableIndex(int from, {bool includeSelf = false}) {
    final n = players.length;
    final start = includeSelf ? 0 : 1;
    for (var k = start; k <= n; k++) {
      final i = (from + k) % n;
      if (players[i].playable) return i;
    }
    return _firstAliveFrom(from + 1);
  }

  int _nextAliveIndex(int from) => _nextPlayableIndex(from);

  RulePlayer? get currentPlayer =>
      turnIndex == null ? null : players[turnIndex!];

  int get totalDice => players.fold<int>(0, (s, p) => s + p.dice);

  bool get bidderMayChangeFace => bidderMayChangeFaceFor(currentPlayer?.id);

  /// A player who already lived through their palifico round may change the
  /// face even during a later palifico round.
  bool bidderMayChangeFaceFor(String? playerId) {
    if (playerId == null) return false;
    for (final p in players) {
      if (p.id == playerId) return p.palificoUsed && !p.palifico;
    }
    return false;
  }

  bool canCallCalza(String playerId) {
    if (phase != Phase.bidding) return false;
    if (lastBid == null) return false;
    if (!PerudoRules.calzaAvailable(
        palificoRound: palificoRound, playersInGame: alivePlayers.length)) {
      return false;
    }
    if (currentPlayer?.id == playerId) {
      return false; // cannot calza yourself out of your own turn
    }
    final i = players.indexWhere((x) => x.id == playerId);
    if (i < 0) return false;
    return players[i].playable;
  }

  String? placeBid(String playerId, Bid bid) {
    if (phase != Phase.bidding) return 'La fase non è di dichiarazione';
    final cur = currentPlayer;
    if (cur == null || cur.id != playerId) return 'Non è il tuo turno';
    if (!PerudoRules.isValidRaise(
      lastBid,
      bid,
      palificoRound: palificoRound,
      bidderMayChangeFace: bidderMayChangeFace,
      totalDice: totalDice,
    )) {
      return 'Dichiarazione non valida';
    }
    lastBid = bid;
    lastBidderId = playerId;
    turnIndex = _nextAliveIndex(turnIndex!);
    return null;
  }

  String? callDudo(String playerId) {
    if (phase != Phase.bidding) return 'La fase non è di dichiarazione';
    final cur = currentPlayer;
    if (cur == null || cur.id != playerId) return 'Non è il tuo turno';
    final bid = lastBid;
    if (bid == null) return 'Nessuna dichiarazione da dubitare';
    final all = dice.values.expand((e) => e).toList();
    final matching =
        PerudoRules.countMatching(bid, all, palificoRound: palificoRound);
    final holds = matching >= bid.qty;
    final loserId = holds ? playerId : lastBidderId!;
    reveal = RevealResult(
      kind: RevealKind.dudo,
      callerId: playerId,
      bidderId: lastBidderId!,
      bid: bid,
      dice: Map<String, List<int>>.from(dice),
      matching: matching,
      callerWins: !holds, // the doubter wins when the bid did NOT hold
      loserId: loserId,
    );
    phase = Phase.reveal;
    _loseDie(loserId);
    return null;
  }

  String? callCalza(String playerId) {
    if (!canCallCalza(playerId)) return 'Calza non disponibile';
    final bid = lastBid!;
    final all = dice.values.expand((e) => e).toList();
    final matching =
        PerudoRules.countMatching(bid, all, palificoRound: palificoRound);
    final exact = matching == bid.qty;
    final pj = players.indexWhere((p) => p.id == playerId);
    String? loserId;
    String? gainerId;
    if (exact) {
      if (players[pj].dice < PerudoRules.maxDicePerPlayer) {
        players[pj] = players[pj].copyWith(dice: players[pj].dice + 1);
        gainerId = playerId;
      }
    } else {
      players[pj] = players[pj].copyWith(dice: players[pj].dice - 1);
      loserId = playerId;
      _applyPalificoFlag(pj);
    }
    reveal = RevealResult(
      kind: RevealKind.calza,
      callerId: playerId,
      bidderId: lastBidderId!,
      bid: bid,
      dice: Map<String, List<int>>.from(dice),
      matching: matching,
      callerWins: exact,
      loserId: loserId,
      gainerId: gainerId,
    );
    phase = Phase.reveal;
    if (players[pj].dice <= 0) _markOut(pj);
    return null;
  }

  void _loseDie(String playerId) {
    final i = players.indexWhere((p) => p.id == playerId);
    if (i < 0) return;
    final before = players[i].dice;
    players[i] = players[i].copyWith(dice: max(0, before - 1));
    lastRoundLoserId = playerId;
    _applyPalificoFlag(i);
    if (players[i].dice <= 0) _markOut(i);
  }

  /// Lost fourth die (2 -> 1) triggers a palifico round next round.
  void _applyPalificoFlag(int index) {
    final before = players[index].dice + 1;
    if (players[index].dice == 1 &&
        before == 2 &&
        !players[index].palificoUsed) {
      players[index] = players[index].copyWith(palifico: true);
    }
  }

  void _markOut(int index) {
    players[index] = players[index].copyWith(dice: 0, palifico: false);
    dice.remove(players[index].id);
  }

  void _checkGameOverOrAdvance() {
    final alive = alivePlayers;
    if (alive.length <= 1) {
      winnerId = alive.isEmpty ? null : alive.first.id;
      phase = Phase.gameOver;
      return;
    }
    if (phase == Phase.bidding) {
      // If the player whose turn it was dropped out, move on.
      final cur = currentPlayer;
      if (cur == null || !cur.playable) {
        turnIndex = _firstAliveFrom((turnIndex ?? 0) + 1);
        if (lastBidderId != null &&
            !players.any((p) => p.id == lastBidderId && p.playable)) {
          lastBid = null;
          lastBidderId = null;
        }
      }
    }
  }

  /// Called by the host after a disconnect during the reveal screen.
  void finishRevealIfNeeded() {
    if (phase == Phase.reveal && alivePlayers.length <= 1) {
      winnerId = alivePlayers.isEmpty ? null : alivePlayers.first.id;
      phase = Phase.gameOver;
    }
  }

  // ---------------------------------------------------------------- views ---

  /// JSON snapshot for one client: other players' dice are redacted until
  /// the reveal phase.
  Map<String, dynamic> toViewFor(String? viewerId) {
    final showAll = phase == Phase.reveal || phase == Phase.gameOver;
    final diceView = <String, dynamic>{};
    dice.forEach((k, v) {
      if (showAll || k == viewerId) {
        diceView[k] = v;
      } else {
        diceView[k] = null; // hidden
      }
    });
    return {
      'players': players
          .map((p) => {
                'id': p.id,
                'name': p.name,
                'dice': p.dice,
                'palifico': p.palifico,
                'palificoUsed': p.palificoUsed,
                'connected': p.connected,
              })
          .toList(),
      'phase': phase.name,
      'roundNumber': roundNumber,
      'starterIndex': starterIndex,
      'turnIndex': turnIndex,
      'turnPlayerId': currentPlayer?.id,
      'lastBid': lastBid?.toJson(),
      'lastBidderId': lastBidderId,
      'myDice': viewerId == null ? null : dice[viewerId],
      'dice': diceView,
      'reveal': reveal?.toJson(),
      'palificoRound': palificoRound,
      'palificoPlayerId': palificoPlayerId,
      'winnerId': winnerId,
      'totalDice': totalDice,
      'startingDice': startingDice,
    };
  }

  static PerudoGame fromView(Map<String, dynamic> j) {
    final g = PerudoGame(
      players: (j['players'] as List)
          .map((e) => RulePlayer(
                id: e['id'] as String,
                name: e['name'] as String,
                dice: e['dice'] as int,
                palifico: (e['palifico'] ?? false) as bool,
                palificoUsed: (e['palificoUsed'] ?? false) as bool,
                connected: (e['connected'] ?? true) as bool,
              ))
          .toList(),
      phase: Phase.values.firstWhere((e) => e.name == j['phase']),
      roundNumber: j['roundNumber'] as int,
      starterIndex: j['starterIndex'] as int?,
      turnIndex: j['turnIndex'] as int?,
      lastBid: j['lastBid'] == null
          ? null
          : Bid.fromJson(Map<String, dynamic>.from(j['lastBid'] as Map)),
      lastBidderId: j['lastBidderId'] as String?,
      reveal: j['reveal'] == null
          ? null
          : RevealResult.fromJson(
              Map<String, dynamic>.from(j['reveal'] as Map)),
      palificoRound: (j['palificoRound'] ?? false) as bool,
      palificoPlayerId: j['palificoPlayerId'] as String?,
      winnerId: j['winnerId'] as String?,
      startingDice: (j['startingDice'] ?? PerudoRules.startingDice) as int,
    );
    final dv = j['dice'] as Map?;
    if (dv != null) {
      dv.forEach((k, v) {
        if (v != null) {
          g.dice[k as String] = (v as List).map((e) => e as int).toList();
        }
      });
    }
    return g;
  }
}
