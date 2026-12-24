import 'package:flutter/foundation.dart';
import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_net/perudo_net.dart';

export 'package:perudo_net/perudo_net.dart';

/// Thin adapter so the game UI can drive either the local host or a remote
/// connection, and listen to it with Flutter's ListenableBuilder.
abstract class Session extends ChangeNotifier {
  PerudoGame? get game;

  /// The player id of this device (null until joined).
  String? get myId;

  bool get isHost;

  /// True when this device is the one that can force the next round.
  bool get canForceNext;

  /// Ids of the players that already confirmed the reveal screen.
  Set<String> get readyIds;

  /// True while this device is trying to get back to the host.
  bool get reconnecting;

  String? get error;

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
  bool get canForceNext => true;

  @override
  Set<String> get readyIds => host.readyIds;

  @override
  bool get reconnecting => false;

  @override
  String? get error => host.lastError;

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

  @override
  bool get canForceNext => false;

  @override
  Set<String> get readyIds => client.readyIds;

  @override
  bool get reconnecting => client.reconnecting;

  @override
  String? get error => client.lastError;

  @override
  void placeBid(Bid bid) => client.placeBid(bid);

  @override
  void callDudo() => client.callDudo();

  @override
  void callCalza() => client.callCalza();

  @override
  void ready() => client.ready();

  @override
  void nextRound() {}

  @override
  void restart() {}

  @override
  void clearError() => client.lastError = null;

  @override
  void dispose() {
    client.removeListener(_relay);
    super.dispose();
  }
}
