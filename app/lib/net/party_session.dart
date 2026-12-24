import 'package:flutter/foundation.dart';
import 'package:party_engine/party_engine.dart';
import 'package:party_net/party_net.dart';

/// One live party game on this phone, either as the LAN host or as a client
/// (LAN guest or online room member). Gives the UI a single shape for both
/// modes — the protocol is identical, only the transport differs.
class PartySession extends ChangeNotifier {
  PartySession.host(this.info, PartyHost this.host) : client = null {
    host!.addListener(_bump);
  }

  PartySession.client(this.info, PartyClient this.client) : host = null {
    client!.addListener(_bump);
  }

  final GameInfo info;
  final PartyHost? host;
  final PartyClient? client;

  void _bump() => notifyListeners();

  bool get isHostPhone => host != null;
  bool get online => client?.online ?? false;
  String? get roomCode => client?.roomCode;

  String? get myId => host != null ? 'host' : client!.myId;

  String? get ownerId {
    if (host != null) return host!.ownerId;
    return client!.ownerId;
  }

  /// Redacted view for this phone.
  Map<String, dynamic>? get view =>
      host != null ? host!.game.viewFor('host') : client!.view;

  String get phase => '${view?['phase'] ?? 'lobby'}';
  bool get connected => host != null || (client?.connected ?? false);
  bool get reconnecting => client?.reconnecting ?? false;
  String? get lastError => host != null ? host!.lastError : client!.lastError;
  List<String> get lanIps => host?.localIps ?? const [];

  /// LAN address to type on the other phones (best guess: first non-loopback).
  String? get lanAddress {
    if (host == null) return null;
    final ips = host!.localIps.where((ip) => !ip.startsWith('127.')).toList();
    if (ips.isEmpty) return null;
    return '${ips.first}:${host!.boundPort}';
  }

  void intent(String name, [Map<String, dynamic>? args]) {
    if (host != null) {
      host!.applyIntent('host', name, args ?? const {});
    } else {
      client!.intent(name, args);
    }
  }

  void start() {
    if (host != null) {
      host!.startGame();
    } else {
      client!.startGame();
    }
  }

  void restart() {
    if (host != null) {
      host!.restart();
    } else {
      client!.restartGame();
    }
  }

  @override
  void dispose() {
    if (host != null) {
      host!.removeListener(_bump);
      host!.stop();
    } else {
      client!.removeListener(_bump);
      client!.disconnect();
    }
    super.dispose();
  }
}
