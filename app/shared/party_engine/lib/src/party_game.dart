import 'dart:math';

import 'party_seat.dart';

/// Base class for every party game in the app.
///
/// A game is a pure state machine: it never touches sockets, files or widgets.
/// The host (LAN device or online room server) feeds it intents and asks it for
/// a redacted view per player. That is what lets one host and one server run
/// every game in the collection.
///
/// Subclasses implement:
///   * [title], [minPlayers], [maxPlayers], [phaseName]
///   * [deal] — build the starting state for a match
///   * [intent] — apply one player action, return an Italian error or null
///   * [publicView] — state everybody may see
///   * [privateView] — the part only [playerId] may see
abstract class PartyGame {
  PartyGame({
    required this.gameId,
    required this.seats,
    required this.rng,
  });

  /// Longest player name accepted. Names travel in every broadcast, so an
  /// unbounded one is a cheap way to inflate the traffic.
  static const int maxNameLength = 24;

  /// Stable id used in the protocol and in the UI registry ('skull', 'coup'…).
  final String gameId;

  final List<PartySeat> seats;
  final Random rng;

  PartyPhase phase = PartyPhase.lobby;

  // ------------------------------------------------------------- contract ---

  /// Human title, Italian (the app is Italian).
  String get title;

  int get minPlayers;
  int get maxPlayers;

  /// Fine-grained phase label shown to players: 'lobby', 'night', 'vote'…
  String get phaseName => phase.name;

  /// Build the starting state for a match. Called for the first match and again
  /// for every rematch.
  void deal();

  /// Apply one player action. Return an Italian error message, or null on
  /// success. Must never throw for a bad intent: validate and return.
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]);

  /// State everybody at the table may see.
  Map<String, dynamic> publicView();

  /// The part of the state only [playerId] may see (own hand, own role…).
  Map<String, dynamic> privateView(String playerId);

  // ---------------------------------------------------------- optional hooks ---

  /// True if [tick] matters (timed games such as Spyfall). The host then calls
  /// it about once per second while the match is running.
  bool get usesClock => false;

  /// Advance the game clock. [dt] is time since the previous tick.
  void tick(Duration dt) {}

  /// A phone dropped out (screen locked, tunnel…). Seats keep [PartySeat.connected]
  /// = false for a grace period; the host calls [eliminate] if it never returns.
  void onDisconnect(String playerId) {}

  void onReconnect(String playerId) {}

  /// The grace period expired: this seat is gone for good. By default the
  /// player is marked out; games may override to fold them instead.
  void eliminate(String playerId) {
    final s = seat(playerId);
    if (s != null && phase == PartyPhase.playing) {
      s.out = true;
    }
  }

  // ------------------------------------------------------------- helpers ---

  PartySeat? seat(String playerId) {
    for (final s in seats) {
      if (s.id == playerId) return s;
    }
    return null;
  }

  /// Seats still taking part in the current round.
  List<PartySeat> get active => seats.where((s) => !s.out).toList();

  /// Every seat except [playerId] — the usual "who else is at the table".
  List<PartySeat> othersThan(String playerId) =>
      seats.where((s) => s.id != playerId).toList(growable: false);

  bool get isOver => phase == PartyPhase.over;

  /// True while the lobby may still accept another phone.
  bool get canJoin =>
      phase == PartyPhase.lobby && seats.length < maxPlayers;

  bool get canStart =>
      phase == PartyPhase.lobby &&
      seats.length >= minPlayers &&
      seats.length <= maxPlayers;

  PartySeat? seatById(String id) => seat(id);

  // ------------------------------------------------------- seat lifecycle ---

  bool addPlayer(String id, String name) {
    if (phase != PartyPhase.lobby) return false;
    if (seats.length >= maxPlayers) return false;
    if (seats.any((s) => s.id == id)) return false;
    // A name is broadcast to every player on every state: keep it short.
    var clean = name.trim();
    if (clean.isEmpty) clean = 'Giocatore';
    if (clean.length > maxNameLength) {
      clean = clean.substring(0, maxNameLength).trimRight();
    }
    seats.add(PartySeat(id: id, name: clean));
    return true;
  }

  void removePlayer(String id) {
    if (phase != PartyPhase.lobby) return;
    seats.removeWhere((s) => s.id == id);
  }

  void disconnectPlayer(String id) {
    final s = seat(id);
    if (s == null) return;
    s.connected = false;
    onDisconnect(id);
  }

  bool reconnectPlayer(String id) {
    final s = seat(id);
    if (s == null) return false;
    s.connected = true;
    onReconnect(id);
    return true;
  }

  /// Drop a seat regardless of phase (ghost cleanup before a match).
  void kickPlayer(String id) {
    seats.removeWhere((s) => s.id == id);
  }

  /// Remove a seat that is out and no longer needed, used by games where
  /// eliminated players leave the table entirely.
  void prune() {
    if (phase == PartyPhase.lobby) return;
    seats.removeWhere((s) => s.out && !s.connected);
  }

  // -------------------------------------------------------------- views ---

  /// Full redacted view sent over the wire.
  ///
  /// Keys the UI can rely on for every game:
  ///   gameId, phase ('lobby'|'playing'|'over'), phaseName, you, seats,
  ///   public, me, minPlayers, maxPlayers, canStart.
  Map<String, dynamic> viewFor(String playerId) => {
        'gameId': gameId,
        'phase': phase.name,
        'phaseName': phaseName,
        'you': playerId,
        'seats': seats.map((s) => s.toJson()).toList(growable: false),
        'public': publicView(),
        'me': privateView(playerId),
        'minPlayers': minPlayers,
        'maxPlayers': maxPlayers,
        'canStart': canStart,
        'canJoin': canJoin,
      };
}
