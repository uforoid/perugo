import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

import 'host_service.dart';
import 'notifier.dart';

/// One online match: an authoritative [HostService] with no local device, plus
/// the bookkeeping the room registry needs.
class Room {
  Room({required this.code, required this.host, required this.created})
      : touched = created;

  final String code;
  final HostService host;
  final DateTime created;
  DateTime touched;

  int get players => host.game.players.length;
  bool get isEmpty => host.sockets.isEmpty;
  Phase get phase => host.game.phase;

  void touch() => touched = DateTime.now();

  Map<String, dynamic> toInfo() => {
        'code': code,
        'players': players,
        'phase': phase.name,
        'canJoin': phase == Phase.lobby,
      };
}

/// Online room server.
///
/// Phones create a room with `POST <base>/room` and receive a short code; they
/// then open `GET <base>/ws?code=XXXX` as a WebSocket. That socket is handed
/// straight to the room's [HostService], so an online match speaks exactly the
/// same messages as a LAN one — the game rules live in one place only.
///
/// TLS is terminated by nginx in front of this process.
class RoomServer with MiniNotifier {
  RoomServer({
    this.port = kOnlinePort,
    this.bindAddress = '127.0.0.1',
    this.maxRooms = 200,
    this.pathPrefix = kOnlinePath,
    Random? rng,
    this.emptyRoomTtl = const Duration(minutes: 10),
    this.roomMaxAge = const Duration(hours: 6),
  }) : _rng = rng ?? Random.secure();

  final int port;
  final String bindAddress;
  final int maxRooms;
  final String pathPrefix;
  final Random _rng;

  /// A room with nobody connected for this long is dropped.
  Duration emptyRoomTtl;

  /// Hard cap on a room's lifetime.
  Duration roomMaxAge;

  /// Requests per minute per IP, separately for creating and for probing rooms.
  int createPerMinute = 20;
  int probePerMinute = 60;

  HttpServer? _http;
  Timer? _reaper;
  final Map<String, Room> _rooms = {};
  final Map<String, List<DateTime>> _createHits = {};
  final Map<String, List<DateTime>> _probeHits = {};

  int roomsCreatedTotal = 0;
  int roomsExpiredTotal = 0;
  String? lastError;

  bool get isRunning => _http != null;
  int get boundPort => _http?.port ?? port;
  int get roomCount => _rooms.length;
  List<Room> get rooms => _rooms.values.toList(growable: false);
  Room? room(String code) => _rooms[code.toUpperCase()];

  // ------------------------------------------------------------- lifecycle ---

  Future<void> start() async {
    if (isRunning) return;
    _http = await HttpServer.bind(bindAddress, port);
    _http!.listen(_handleRequest, onError: (_) {});
    _reaper = Timer.periodic(const Duration(seconds: 30), (_) => _sweep());
    notifyListeners();
  }

  Future<void> stop() async {
    _reaper?.cancel();
    _reaper = null;
    for (final r in _rooms.values) {
      await r.host.stop();
    }
    _rooms.clear();
    await _http?.close(force: true);
    _http = null;
    notifyListeners();
  }

  // ------------------------------------------------------------- transport ---

  Future<void> _handleRequest(HttpRequest req) async {
    final ip = _clientIp(req);
    final path = req.uri.path;
    try {
      if (path == '$pathPrefix/health') {
        return _json(req, 200, {
          'ok': true,
          'rooms': _rooms.length,
          'created': roomsCreatedTotal,
          'expired': roomsExpiredTotal,
        });
      }
      if (path == '$pathPrefix/room' && req.method == 'POST') {
        return await _createRoom(req, ip);
      }
      if (path == '$pathPrefix/ws') {
        return await _openSocket(req, ip);
      }
      if (path.startsWith('$pathPrefix/room/')) {
        final code = path.substring('$pathPrefix/room/'.length).toUpperCase();
        return _probeRoom(req, ip, code);
      }
      _json(req, 404, {'error': 'not found'});
    } catch (e) {
      lastError = '$e';
      try {
        _json(req, 500, {'error': 'server error'});
      } catch (_) {}
    }
  }

  Future<void> _createRoom(HttpRequest req, String ip) async {
    if (!_allow(_createHits, ip, createPerMinute)) {
      return _json(req, 429, {'error': 'troppe stanze, riprova tra un minuto'});
    }
    if (_rooms.length >= maxRooms) {
      return _json(req, 503, {'error': 'server pieno, riprova più tardi'});
    }
    final code = _newCode();
    final host = HostService(gameName: 'PerUgo $code', rng: _rng);
    host.announceEnabled = false; // never announce: this room is not on a LAN
    host.startHeadless();
    final room = Room(code: code, host: host, created: DateTime.now());
    _rooms[code] = room;
    host.addListener(() => room.touch());
    roomsCreatedTotal++;
    notifyListeners();
    _json(req, 201, room.toInfo());
  }

  void _probeRoom(HttpRequest req, String ip, String code) {
    if (!_allow(_probeHits, ip, probePerMinute)) {
      return _json(req, 429, {'error': 'troppe richieste'});
    }
    final room = _rooms[code];
    if (room == null) {
      // Guessing codes is the only way in: count the misses per IP.
      _miss(ip);
      return _json(req, 404, {'error': 'stanza non trovata'});
    }
    room.touch();
    _json(req, 200, room.toInfo());
  }

  Future<void> _openSocket(HttpRequest req, String ip) async {
    final code = (req.uri.queryParameters['code'] ?? '').toUpperCase();
    final room = _rooms[code];
    if (room == null) {
      _miss(ip);
      return _json(req, 404, {'error': 'stanza non trovata'});
    }
    if (!WebSocketTransformer.isUpgradeRequest(req)) {
      return _json(req, 400, {'error': 'websocket richiesto'});
    }
    final ws = await WebSocketTransformer.upgrade(req);
    room.touch();
    // The same protocol handler used by a LAN host: the room server only
    // decides *which* game the socket belongs to.
    room.host.handleSocket(ws);
    notifyListeners();
  }

  // ---------------------------------------------------------------- helpers ---

  String _clientIp(HttpRequest req) {
    final fwd = req.headers.value('x-forwarded-for');
    if (fwd != null && fwd.trim().isNotEmpty) {
      return fwd.split(',').first.trim();
    }
    return req.connectionInfo?.remoteAddress.address ?? 'unknown';
  }

  bool _allow(Map<String, List<DateTime>> hits, String ip, int perMinute) {
    final now = DateTime.now();
    final list = hits.putIfAbsent(ip, () => []);
    list.removeWhere((t) => now.difference(t) > const Duration(minutes: 1));
    if (list.length >= perMinute) return false;
    list.add(now);
    return true;
  }

  /// Records a failed code guess; after 15 misses in a minute the IP is
  /// throttled by [_allow] for a while.
  void _miss(String ip) {
    final hits = _createHits; // shared bucket keeps the code simple
    final now = DateTime.now();
    final list = hits.putIfAbsent('miss:$ip', () => []);
    list.removeWhere((t) => now.difference(t) > const Duration(minutes: 1));
    list.add(now);
    if (list.length > 15) {
      // Burn the quota for probes so guessing stops paying off.
      _probeHits.putIfAbsent(ip, () => []).add(now);
    }
  }

  String _newCode() {
    for (var attempt = 0; attempt < 500; attempt++) {
      final code = List.generate(
        kRoomCodeLength,
        (_) => kRoomCodeAlphabet[_rng.nextInt(kRoomCodeAlphabet.length)],
      ).join();
      if (!_rooms.containsKey(code)) return code;
    }
    // Astronomically unlikely; fall back to a longer code.
    return '${DateTime.now().microsecondsSinceEpoch}'.substring(6);
  }

  /// Runs the room reaper now (the server also does this every 30 s). Public so
  /// tests can drive expiry without waiting.
  void sweepNow() => _sweep();

  void _sweep() {
    final now = DateTime.now();
    final dead = <String>[];
    for (final r in _rooms.values) {
      // touched moves on every join, leave and game update, so an empty room
      // expires exactly emptyRoomTtl after its last phone left.
      if (r.isEmpty && now.difference(r.touched) > emptyRoomTtl) {
        dead.add(r.code);
      } else if (now.difference(r.created) > roomMaxAge) {
        dead.add(r.code);
      }
    }
    for (final code in dead) {
      final room = _rooms.remove(code);
      roomsExpiredTotal++;
      room?.host.stop();
    }
    if (dead.isNotEmpty) notifyListeners();
  }

  void _json(HttpRequest req, int status, Map<String, dynamic> body) {
    req.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    req.response.close();
  }
}
