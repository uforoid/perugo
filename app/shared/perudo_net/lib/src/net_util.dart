import 'dart:async';
import 'dart:io';

/// Returns every non-loopback IPv4 address of this device, e.g. 192.168.43.1.
Future<List<String>> localIPv4s() async {
  final out = <String>[];
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (final i in ifaces) {
      for (final a in i.addresses) {
        if (!a.isLoopback && !a.address.startsWith('169.254.')) {
          out.add(a.address);
        }
      }
    }
  } catch (_) {}
  return out;
}

/// Candidate limited-broadcast addresses for the local subnets.
/// Dart does not expose the netmask, so a /24 is assumed (true for Android and
/// iOS hotspots) plus the global limited broadcast.
Future<List<String>> broadcastTargets({List<String>? extraIps}) async {
  final targets = <String>{'255.255.255.255'};
  final ips = <String>{...await localIPv4s(), ...?extraIps};
  for (final ip in ips) {
    final p = ip.split('.');
    if (p.length == 4) {
      targets.add('${p[0]}.${p[1]}.${p[2]}.255');
    }
  }
  return targets.toList();
}

/// A UDP socket that survives failed broadcasts.
///
/// On BSD/macOS (and therefore iOS) a broadcast send with no route is reported
/// asynchronously on the socket instead of being thrown, and it can take the
/// socket down with it. This channel notices that, stops broadcasting and
/// re-binds itself, so the unicast discovery probe/reply keeps working.
class UdpChannel {
  UdpChannel({
    required this.port,
    required this.onPacket,
    this.reuseAddress = true,
  });

  final int port;
  final bool reuseAddress;
  final void Function(Datagram datagram) onPacket;

  RawDatagramSocket? _sock;
  StreamSubscription<RawSocketEvent>? _sub;
  Timer? _rebindTimer;
  bool _closed = false;
  bool _rebinding = false;

  /// Goes false after the first socket error: from then on broadcasts are
  /// skipped (they are what breaks things) and only unicast is used.
  bool broadcastUsable = true;

  /// How many times the socket had to be re-created (diagnostics/tests).
  int rebindCount = 0;

  bool get isOpen => _sock != null;
  int get boundPort => _sock?.port ?? port;

  Future<void> open() async {
    if (_closed || _sock != null) return;
    try {
      final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port,
          reuseAddress: reuseAddress);
      if (broadcastUsable) sock.broadcastEnabled = true;
      _sock = sock;
      _sub = sock.listen((event) {
        if (event != RawSocketEvent.read) return;
        try {
          Datagram? d;
          while ((d = sock.receive()) != null) {
            onPacket(d!);
          }
        } catch (_) {
          // A malformed packet must never take the channel down.
        }
      }, onError: (_) {
        _handleBroken();
      }, onDone: _handleBroken);
    } on SocketException {
      // Port busy / not available: the caller falls back to manual IP entry.
    }
  }

  void _handleBroken() {
    broadcastUsable = false;
    _scheduleRebind();
  }

  void _scheduleRebind() {
    if (_closed || _rebinding) return;
    _rebinding = true;
    _rebindTimer?.cancel();
    _rebindTimer = Timer(const Duration(milliseconds: 250), () async {
      _rebinding = false;
      if (_closed) return;
      await _teardown();
      if (_closed) return;
      rebindCount++;
      await open();
    });
  }

  Future<void> _teardown() async {
    await _sub?.cancel();
    _sub = null;
    try {
      _sock?.close();
    } catch (_) {}
    _sock = null;
  }

  /// Sends one datagram. Never throws: a failure only costs one datagram.
  bool send(List<int> data, String address, int targetPort) {
    final sock = _sock;
    if (sock == null) return false;
    try {
      sock.send(data, InternetAddress(address), targetPort);
      return true;
    } catch (_) {
      _handleBroken();
      return false;
    }
  }

  Future<void> close() async {
    _closed = true;
    _rebindTimer?.cancel();
    _rebindTimer = null;
    await _teardown();
  }
}
