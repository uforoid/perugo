import 'dart:async';
import 'dart:convert';

import 'package:perudo_net/perudo_net.dart'
    show MiniNotifier, UdpChannel, broadcastTargets;

import 'party_protocol.dart';

/// Client-side LAN discovery for the whole collection: probes UDP 47840 and
/// collects the answers, keeping only the rooms of the game we are looking for.
class PartyDiscovery with MiniNotifier {
  UdpChannel? _channel;
  Timer? _retry;
  int _targetPort = kPartyDiscoveryPort;
  final Map<String, PartyAnnouncement> _found = {};
  final Map<String, DateTime> _seen = {};

  /// How long a room stays listed without answering a probe.
  Duration ttl = const Duration(seconds: 6);

  /// When set, only rooms of this game are listed.
  String? gameId;

  /// Set to false to probe the loopback address only (tests, or as a fallback
  /// on machines where a broadcast cannot be routed).
  bool broadcastProbe = true;

  List<PartyAnnouncement> get rooms {
    final list = _found.values.toList(growable: false);
    if (gameId == null) return list;
    return list.where((r) => r.gameId == gameId).toList(growable: false);
  }

  bool get isRunning => _channel?.isOpen ?? false;

  Future<void> start({
    int port = kPartyDiscoveryPort,
    Duration retry = const Duration(seconds: 2),
    String? onlyGame,
  }) async {
    if (_channel != null) return;
    gameId = onlyGame ?? gameId;
    _targetPort = port;
    final channel = UdpChannel(
      port: 0,
      reuseAddress: false,
      onPacket: (d) {
        final msg = utf8.decode(d.data, allowMalformed: true);
        final ann = PartyAnnouncement.parse(msg);
        if (ann == null) return;
        final key = '${ann.gameId}@${d.address.address}:${ann.port}';
        _found[key] = PartyAnnouncement(
          gameId: ann.gameId,
          host: d.address.address,
          port: ann.port,
          name: ann.name,
          players: ann.players,
          maxPlayers: ann.maxPlayers,
        );
        _seen[key] = DateTime.now();
        notifyListeners();
      },
    );
    _channel = channel;
    await channel.open();
    await probe();
    _retry = Timer.periodic(retry, (_) {
      probe();
      _prune();
    });
  }

  Future<void> probe() async {
    final channel = _channel;
    if (channel == null) return;
    final data = utf8.encode(gameId == null
        ? '$kPartyMagic-DISCOVER'
        : '$kPartyMagic-DISCOVER|$gameId');
    channel.send(data, '127.0.0.1', _targetPort);
    if (!broadcastProbe || !channel.broadcastUsable) return;
    for (final t in await broadcastTargets()) {
      channel.send(data, t, _targetPort);
    }
  }

  void clear() {
    _found.clear();
    _seen.clear();
    notifyListeners();
  }

  void _prune() {
    final cutoff = DateTime.now().subtract(ttl);
    final stale = _seen.entries
        .where((e) => e.value.isBefore(cutoff))
        .map((e) => e.key)
        .toList();
    if (stale.isEmpty) return;
    for (final k in stale) {
      _seen.remove(k);
      _found.remove(k);
    }
    notifyListeners();
  }

  Future<void> stop() async {
    _retry?.cancel();
    _retry = null;
    await _channel?.close();
    _channel = null;
  }
}
