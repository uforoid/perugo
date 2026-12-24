import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:party_engine/party_engine.dart';
import 'package:perudo_net/perudo_net.dart' show MiniNotifier;

import 'party_host.dart';
import 'party_protocol.dart';

/// One online room: an authoritative headless [PartyHost] plus bookkeeping.
class PartyRoom {
  PartyRoom({
    required this.code,
    required this.host,
    required this.created,
    required this.info,
  }) : touched = created;

  final String code;
  final PartyHost host;
  final GameInfo info;
  final DateTime created;
  DateTime touched;

  String get gameId => info.id;
  int get players => host.game.seats.length;
  int get maxPlayers => host.game.maxPlayers;
  bool get isEmpty => host.sockets.isEmpty;
  String get phase => host.game.phase.name;

  void touch() => touched = DateTime.now();

  Map<String, dynamic> toInfo() => {
        'code': code,
        'gameId': gameId,
        'title': info.title,
        'players': players,
        'maxPlayers': maxPlayers,
        'phase': phase,
        'canJoin': host.game.canJoin,
      };
}

/// Online room server for the whole collection.
///
/// `POST <base>/room?game=skull` creates a room and answers with a 4-letter
/// code; `GET <base>/ws?code=XXXX` upgrades and hands the socket to that room's
/// [PartyHost] — the very same handler a LAN host uses, so every game speaks
/// one protocol in both modes. TLS is terminated by nginx in front of this.
class PartyRoomServer with MiniNotifier {
  PartyRoomServer({
    required this.games,
    this.port = kPartyServerPort,
    this.bindAddress = '127.0.0.1',
    this.maxRooms = 300,
    this.pathPrefix = kPartyPath,
    Random? rng,
    this.emptyRoomTtl = const Duration(minutes: 10),
    this.roomMaxAge = const Duration(hours: 6),
  }) : _rng = rng ?? Random.secure();

  /// Catalogue of playable games, keyed by game id.
  final Map<String, GameInfo> games;

  final int port;
  final String bindAddress;
  final int maxRooms;
  final String pathPrefix;
  final Random _rng;

  Duration emptyRoomTtl;
  Duration roomMaxAge;

  int createPerMinute = 20;
  int probePerMinute = 60;

  HttpServer? _http;
  Timer? _reaper;
  final Map<String, PartyRoom> _rooms = {};
  final Map<String, List<DateTime>> _createHits = {};
  final Map<String, List<DateTime>> _probeHits = {};

  /// How many per-IP entries the throttles hold (used by the tests that check
  /// the bookkeeping is swept and cannot grow without bound).
  int get throttleKeysForTest => _createHits.length + _probeHits.length;

  int roomsCreatedTotal = 0;
  int roomsExpiredTotal = 0;
  String? lastError;

  bool get isRunning => _http != null;
  int get boundPort => _http?.port ?? port;
  int get roomCount => _rooms.length;
  List<PartyRoom> get rooms => _rooms.values.toList(growable: false);
  PartyRoom? room(String code) => _rooms[code.toUpperCase()];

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
        final perGame = <String, int>{};
        for (final r in _rooms.values) {
          perGame[r.gameId] = (perGame[r.gameId] ?? 0) + 1;
        }
        return _json(req, 200, {
          'ok': true,
          'rooms': _rooms.length,
          'created': roomsCreatedTotal,
          'expired': roomsExpiredTotal,
          'games': perGame,
          'catalog': games.keys.toList(growable: false),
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
    var gameId = req.uri.queryParameters['game'] ?? '';
    if (gameId.isEmpty) {
      // The body may carry it too: {"game":"skull"}
      try {
        final body = await utf8.decoder.bind(req).join();
        if (body.isNotEmpty) {
          final j = jsonDecode(body);
          if (j is Map && j['game'] is String) gameId = j['game'] as String;
        }
      } catch (_) {}
    }
    final info = games[gameId];
    if (info == null) {
      return _json(req, 404, {'error': 'gioco sconosciuto'});
    }
    final code = _newCode();
    final game = info.create(_rng);
    final host = PartyHost(game: game, gameName: info.title);
    host.announceEnabled = false; // this room is not on a LAN
    host.startHeadless();
    final room =
        PartyRoom(code: code, host: host, created: DateTime.now(), info: info);
    _rooms[code] = room;
    host.addListener(room.touch);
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
      _miss(ip);
      return _json(req, 404, {'error': 'stanza non trovata'});
    }
    room.touch();
    _json(req, 200, room.toInfo());
  }

  Future<void> _openSocket(HttpRequest req, String ip) async {
    // Same budget as the room probe: without this the socket path is an
    // unthrottled oracle to enumerate room codes with.
    if (!_allow(_probeHits, ip, probePerMinute)) {
      return _json(req, 429, {'error': 'troppe richieste'});
    }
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
    room.host.handleSocket(ws);
    notifyListeners();
  }

  // ---------------------------------------------------------------- helpers ---

  String _clientIp(HttpRequest req) {
    // nginx sets X-Real-IP from $remote_addr, which the client cannot forge.
    final real = req.headers.value('x-real-ip');
    if (real != null && real.trim().isNotEmpty) return real.trim();
    // Fall back to the LAST X-Forwarded-For entry: nginx appends the peer it
    // saw, while everything the client sent sits to its left.
    final fwd = req.headers.value('x-forwarded-for');
    if (fwd != null && fwd.trim().isNotEmpty) {
      final parts = fwd.split(',').where((e) => e.trim().isNotEmpty).toList();
      if (parts.isNotEmpty) return parts.last.trim();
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

  void _miss(String ip) {
    final now = DateTime.now();
    final list = _createHits.putIfAbsent('miss:$ip', () => []);
    list.removeWhere((t) => now.difference(t) > const Duration(minutes: 1));
    list.add(now);
    if (list.length > 15) {
      _probeHits.putIfAbsent(ip, () => []).add(now);
    }
  }

  String _newCode() {
    for (var attempt = 0; attempt < 500; attempt++) {
      final code = List.generate(
        kPartyRoomCodeLength,
        (_) =>
            kPartyRoomCodeAlphabet[_rng.nextInt(kPartyRoomCodeAlphabet.length)],
      ).join();
      if (!_rooms.containsKey(code)) return code;
    }
    // Never fall back to anything time-derived (predictable): keep drawing.
    return List.generate(
      kPartyRoomCodeLength + 2,
      (_) => kPartyRoomCodeAlphabet[_rng.nextInt(kPartyRoomCodeAlphabet.length)],
    ).join();
  }

  void sweepNow() => _sweep();

  void _sweep() {
    final now = DateTime.now();
    // Throttle bookkeeping: drop keys whose window has expired, so a flood of
    // (possibly spoofed) addresses cannot grow these maps for ever.
    void prune(Map<String, List<DateTime>> hits) {
      hits.removeWhere((_, list) {
        list.removeWhere((t) => now.difference(t) > const Duration(minutes: 1));
        return list.isEmpty;
      });
    }

    prune(_createHits);
    prune(_probeHits);
    final dead = <String>[];
    for (final r in _rooms.values) {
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
