import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:perudo_protocol/perudo_protocol.dart';

import 'net_util.dart';
import 'notifier.dart';

class FoundHost {
  final String host;
  final int port;
  final String gameName;
  final int players;

  const FoundHost({
    required this.host,
    required this.port,
    required this.gameName,
    required this.players,
  });

  String get key => '$host:$port';

  @override
  String toString() => '$gameName @ $host:$port ($players)';
}

/// Client-side LAN discovery: broadcasts a probe on UDP 47820 and collects the
/// answers from any Perudo host on the hotspot.
class DiscoveryService with MiniNotifier {
  RawDatagramSocket? _sock;
  StreamSubscription<RawSocketEvent>? _sub;
  Timer? _retry;
  int _targetPort = kDiscoveryPort;
  final Map<String, FoundHost> _found = {};
  final Map<String, DateTime> _seen = {};

  /// How long a host stays in the list without answering a probe.
  Duration ttl = const Duration(seconds: 6);

  List<FoundHost> get hosts => _found.values.toList(growable: false);

  bool get isRunning => _sock != null;

  Future<void> start({
    int port = kDiscoveryPort,
    Duration retry = const Duration(seconds: 2),
  }) async {
    if (_sock != null) return;
    _targetPort = port;
    try {
      // Bind an ephemeral port: the host answers unicast to whoever probed, so
      // no port is shared with the host and several clients can discover at once.
      final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      _sock = sock;
      _sub = sock.listen((event) {
        if (event != RawSocketEvent.read) return;
        Datagram? d;
        while ((d = sock.receive()) != null) {
          final msg = utf8.decode(d!.data, allowMalformed: true);
          final ann = Announcement.parse(msg);
          if (ann == null) continue;
          final ip = d.address.address;
          final found = FoundHost(
            host: ip,
            port: ann.port,
            gameName: ann.gameName,
            players: ann.players,
          );
          _found[found.key] = found;
          _seen[found.key] = DateTime.now();
          notifyListeners();
        }
      }, onError: (_) {
        // BSD/macOS reports a failed broadcast asynchronously on the socket.
      });
      await probe();
      _retry = Timer.periodic(retry, (_) {
        probe();
        _prune();
      });
    } on SocketException {
      // Port busy — discovery stays unavailable, manual IP entry still works.
    }
  }

  Future<void> probe() async {
    final sock = _sock;
    if (sock == null) return;
    final data = utf8.encode('$kMagic-DISCOVER');
    for (final t in await broadcastTargets()) {
      try {
        sock.send(data, InternetAddress(t), _targetPort);
      } catch (_) {}
    }
    // Direct probe to loopback so tests and same-device runs work.
    try {
      sock.send(data, InternetAddress.loopbackIPv4, _targetPort);
    } catch (_) {}
  }

  void clear() {
    _found.clear();
    _seen.clear();
    notifyListeners();
  }

  /// Drops hosts that stopped answering (room closed, phone out of range).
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
    await _sub?.cancel();
    _sub = null;
    _sock?.close();
    _sock = null;
  }

  Future<void> dispose() async {
    await stop();
  }
}
