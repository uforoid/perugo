import 'bid.dart';

/// A player as seen by the rules engine.
class RulePlayer {
  final String id;
  final String name;
  final int dice;

  /// True for the single round right after this player lost their 4th die.
  final bool palifico;

  /// True if this player has already had their palifico round (they may then
  /// change the face during any later palifico round).
  final bool palificoUsed;

  /// False while the phone is offline (grace period before elimination).
  final bool connected;

  const RulePlayer({
    required this.id,
    required this.name,
    required this.dice,
    this.palifico = false,
    this.palificoUsed = false,
    this.connected = true,
  });

  /// Has dice and is online: only these players get turns.
  bool get playable => dice > 0 && connected;

  RulePlayer copyWith(
          {int? dice, bool? palifico, bool? palificoUsed, bool? connected}) =>
      RulePlayer(
        id: id,
        name: name,
        dice: dice ?? this.dice,
        palifico: palifico ?? this.palifico,
        palificoUsed: palificoUsed ?? this.palificoUsed,
        connected: connected ?? this.connected,
      );
}

/// Immutable-ish collection of the official Perudo bid rules.
class PerudoRules {
  static const int maxDicePerPlayer = 5;
  static const int startingDice = 5;
  static const int minPlayers = 2;
  static const int maxPlayers = 6;

  /// Is [candidate] a legal raise over [previous] in the current round state?
  ///
  /// Set [palificoRound] when the round is a palifico round and
  /// [bidderMayChangeFace] when the player making the bid already had their
  /// palifico round (they are allowed to change face even in a palifico round).
  static bool isValidRaise(
    Bid? previous,
    Bid candidate, {
    required bool palificoRound,
    bool bidderMayChangeFace = false,
    required int totalDice,
  }) {
    if (candidate.qty < 1 || candidate.qty > totalDice) return false;
    if (candidate.face < 1 || candidate.face > 6) return false;

    // Opening bid of a round.
    if (previous == null) {
      if (candidate.isPaco) {
        // Aces may only open a palifico round, and only by a palifico player.
        return palificoRound;
      }
      return true;
    }

    if (palificoRound && !bidderMayChangeFace) {
      // Only the quantity may be raised, face is frozen.
      return candidate.face == previous.face && candidate.qty > previous.qty;
    }

    // Normal round (or a veteran player during a palifico round).
    if (previous.isPaco) {
      if (candidate.isPaco) return candidate.qty > previous.qty;
      // Back to numbers: at least double + 1.
      return candidate.qty >= previous.qty * 2 + 1;
    } else {
      if (candidate.isPaco) {
        // Half the previous quantity, rounded up.
        return candidate.qty >= (previous.qty + 1) ~/ 2;
      }
      if (candidate.face > previous.face) return candidate.qty >= previous.qty;
      // Raising the quantity allows any face (even a lower one).
      if (candidate.qty > previous.qty) return true;
      if (candidate.face == previous.face) return candidate.qty > previous.qty;
      return false;
    }
  }

  /// Every legal raise over [previous], used by the UI to build the bid picker.
  static List<Bid> legalRaises({
    Bid? previous,
    required bool palificoRound,
    bool bidderMayChangeFace = false,
    required int totalDice,
  }) {
    final out = <Bid>[];
    for (var face = 1; face <= 6; face++) {
      for (var qty = 1; qty <= totalDice; qty++) {
        final b = Bid(qty, face);
        if (isValidRaise(previous, b,
            palificoRound: palificoRound,
            bidderMayChangeFace: bidderMayChangeFace,
            totalDice: totalDice)) {
          out.add(b);
        }
      }
    }
    return out;
  }

  /// How many dice on the table count for [face] given [allDice].
  ///
  /// Pacos are wild unless [palificoRound] is true, in which case they only
  /// count as pacos.
  static int countMatching(
    Bid bid,
    List<int> allDice, {
    required bool palificoRound,
  }) {
    var n = 0;
    for (final d in allDice) {
      if (d == bid.face) {
        n++;
      } else if (!palificoRound && bid.face != 1 && d == 1) {
        n++;
      }
    }
    return n;
  }

  /// Returns true if the bidder of [bid] wins the challenge (i.e. the bid was
  /// at least met).
  static bool bidHolds(
    Bid bid,
    List<int> allDice, {
    required bool palificoRound,
  }) =>
      countMatching(bid, allDice, palificoRound: palificoRound) >= bid.qty;

  /// Calza ("exactly right") — only valid outside palifico rounds and with
  /// more than two players in the game.
  static bool calzaAvailable(
          {required bool palificoRound, required int playersInGame}) =>
      !palificoRound && playersInGame > 2;

  static bool calzaHolds(
    Bid bid,
    List<int> allDice, {
    required bool palificoRound,
  }) =>
      countMatching(bid, allDice, palificoRound: palificoRound) == bid.qty;
}
