/// One seat at a party-game table.
class PartySeat {
  PartySeat({required this.id, required this.name});

  final String id;
  String name;

  /// False while the phone is offline. A seat is kept for a grace period so a
  /// locked screen does not cost the player the game.
  bool connected = true;

  /// True when the player is out of the current round/match (no cards, dead,
  /// eliminated). Games decide what that means for them.
  bool out = false;

  /// Running score, for the games that keep one.
  int score = 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'connected': connected,
        'out': out,
        'score': score,
      };
}

/// High level phase of any game. Games expose their own finer-grained phase
/// through [PartyGame.phaseName].
enum PartyPhase { lobby, playing, over }
