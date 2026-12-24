import 'package:flutter/foundation.dart';
import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_net/perudo_net.dart';

export 'package:perudo_net/perudo_net.dart';

/// Thin adapter so the game UI can drive the local host, a LAN client or an
/// online room client, and listen to it with Flutter's ListenableBuilder.
abstract class Session extends ChangeNotifier {
  PerudoGame? get game;

  /// The player id of this device (null until joined).
  String? get myId;

  /// True when this device runs the game itself (LAN host).
  bool get isHost;

  /// True when this device may start the match from the lobby: the LAN host,
  /// or the phone that opened the online room.
  bool get canStart;

  /// True when this device may start another match after a game over.
  bool get canRestart;

  /// True when this device can force the next round.
  bool get canForceNext;

  /// Code of the online room (null in LAN mode).
  String? get roomCode;

  /// True when the match is served by the online room server.
  bool get online;

  /// Ids of the players that already confirmed the reveal screen.
  Set<String> get readyIds;

  /// True while this device is trying to get back to the host.
  bool get reconnecting;

  String? get error;

  void startGame();
  void placeBid(Bid bid);
  void callDudo();
  void callCalza();
  void ready();
  void nextRound();
  void restart();
  void clearError();
}

class HostSession extends Session {
  HostSession(this.host) {
    host.addListener(_relay);
  }

  final HostService host;

  void _relay() => notifyListeners();

  @override
  PerudoGame? get game => host.game;

  @override
  String? get myId => host.hostPlayerId;

  @override
  bool get isHost => true;

  @override
  bool get canStart => true;

  @override
  bool get canRestart => true;

  @override
  bool get canForceNext => true;

  @override
  String? get roomCode => null;

  @override
  bool get online => false;

  @override
  Set<String> get readyIds => host.readyIds;

  @override
  bool get reconnecting => false;

  @override
  String? get error => host.lastError;

  @override
  void startGame() => host.startGame();

  @override
  void placeBid(Bid bid) => host.placeBid(host.hostPlayerId!, bid);

  @override
  void callDudo() => host.callDudo(host.hostPlayerId!);

  @override
  void callCalza() => host.callCalza(host.hostPlayerId!);

  @override
  void ready() => host.markReady(host.hostPlayerId!);

  @override
  void nextRound() => host.forceNextRound();

  @override
  void restart() => host.restart();

  @override
  void clearError() => host.lastError = null;

  @override
  void dispose() {
    host.removeListener(_relay);
    super.dispose();
  }
}

class ClientSession extends Session {
  ClientSession(this.client) {
    client.addListener(_relay);
  }

  final ClientService client;

  void _relay() => notifyListeners();

  @override
  PerudoGame? get game => client.game;

  @override
  String? get myId => client.myId;

  @override
  bool get isHost => false;

  /// Only online, and only for the phone that opened the room: in LAN mode the
  /// host device is the one that starts the match.
  @override
  bool get canStart => client.online && client.isRoomOwner;

  @override
  bool get canRestart => canStart;

  @override
  bool get canForceNext => canStart;

  @override
  String? get roomCode => client.roomCode;

  @override
  bool get online => client.online;

  @override
  Set<String> get readyIds => client.readyIds;

  @override
  bool get reconnecting => client.reconnecting;

  @override
  String? get error => client.lastError;

  @override
  void startGame() => client.startGame();

  @override
  void placeBid(Bid bid) => client.placeBid(bid);

  @override
  void callDudo() => client.callDudo();

  @override
  void callCalza() => client.callCalza();

  @override
  void ready() => client.ready();

  @override
  void nextRound() {
    if (canForceNext) client.forceNext();
  }

  @override
  void restart() {
    if (canRestart) client.restartGame();
  }

  @override
  void clearError() => client.lastError = null;

  @override
  void dispose() {
    client.removeListener(_relay);
    super.dispose();
  }
}
