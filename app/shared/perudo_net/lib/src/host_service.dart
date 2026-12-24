import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

import 'net_util.dart';
import 'notifier.dart';

/// The host device owns the authoritative [PerudoGame], answers LAN discovery
/// probes and serves the WebSocket channel to every phone on the hotspot.
class HostService with MiniNotifier {
  HostService({
    this.gameName = 'PerUgo',
    PerudoGame? game,
    this.gamePort = kGamePort,
    this.discoveryPort = kDiscoveryPort,
    Random? rng,
  })  : game = game ?? PerudoGame(),
        _rng = rng ?? Random.secure();

  final String gameName;
  final PerudoGame game;
  final int gamePort;
  final int discoveryPort;
  final Random _rng;

  HttpServer? _http;
  UdpChannel? _udp;
  Timer? _announceTimer;

  final Map<String, WebSocket> _sockets = {};
  final Set<String> _ready = {};
  final Map<String, Timer> _graceTimers = {};

  /// Secret handed to a seat when it first joins: reconnecting needs the id
  /// AND this token, so a stranger cannot take a seat over.
  final Map<String, String> _seatTokens = {};
  final Random _tokenRng = Random.secure();

  /// Largest frame accepted from a phone.
  static const int maxFrameBytes = 64 * 1024;
  String? hostPlayerId;
  String? lastError;

  /// Player allowed to start the match when there is no local host player
  /// (online rooms: the phone that created the room). Null in LAN mode, where
  /// the device itself drives the game.
  String? ownerId;

  bool _headless = false;

  /// How long a phone may stay offline before it is eliminated from the match.
  Duration gracePeriod = const Duration(seconds: 45);
  List<String> localIps = [];
  bool announceEnabled = true;

  bool get isRunning => _http != null || _headless;
  bool get isHeadless => _headless;
  int get boundPort => _http?.port ?? gamePort;
  Set<String> get readyIds => _ready;
  Map<String, WebSocket> get sockets => _sockets;

  // ------------------------------------------------------------- lifecycle ---

  Future<void> start(
      {String hostName = 'Host', bool addHostPlayer = true}) async {
    if (isRunning) return;
    if (addHostPlayer && hostPlayerId == null) {
      game.addPlayer('host', hostName);
      hostPlayerId = 'host';
    }
    // The default port may be taken by another match on the same hotspot: walk
    // up a few ports until one is free.
    for (var attempt = 0; attempt < 10; attempt++) {
      try {
        _http =
            await HttpServer.bind(InternetAddress.anyIPv4, gamePort + attempt);
        break;
      } on SocketException catch (e) {
        lastError =
            'Impossibile aprire la porta ${gamePort + attempt}: ${e.osError?.message ?? e.message}';
      }
    }
    if (_http == null) {
      notifyListeners();
      return;
    }
    lastError = null; // a previous attempt may have left a message behind
    _http!.listen(_handleRequest);
    await _startUdp();
    localIps = await localIPv4s();
    _announceTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _announce());
    notifyListeners();
  }

  /// Server-side mode: this [HostService] owns the game but binds nothing. The
  /// owning process (the online room server) hands it sockets via
  /// [handleSocket]. No HTTP port, no UDP discovery, no local player.
  void startHeadless() {
    if (isRunning) return;
    hostPlayerId = null;
    _headless = true;
    notifyListeners();
  }

  Future<void> _startUdp() async {
    final channel = UdpChannel(
      port: discoveryPort,
      onPacket: (d) {
        final msg = utf8.decode(d.data, allowMalformed: true);
        if (msg.startsWith('$kMagic-DISCOVER')) {
          _replyTo(d.address.address, d.port);
        }
      },
    );
    _udp = channel;
    await channel.open();
    await _announce();
  }

  List<int> _payload() => utf8.encode(announcePayload(
        host: '0.0.0.0',
        port: boundPort,
        gameName: gameName.replaceAll('|', ' '),
        players: game.players.length,
      ));

  void _replyTo(String address, int port) {
    _udp?.send(_payload(), address, port);
  }

  /// Advertises the room on the local subnet. Skipped as soon as a broadcast
  /// proved unusable (no route) — discovery still works via probe/reply.
  Future<void> _announce() async {
    final channel = _udp;
    if (channel == null || !announceEnabled || !channel.broadcastUsable) return;
    // A room that already started is not joinable: stop advertising it.
    if (game.phase != Phase.lobby) return;
    final payload = _payload();
    for (final t in await broadcastTargets()) {
      channel.send(payload, t, discoveryPort);
    }
  }

  /// Push an announcement right away (on join/leave) so other phones see the
  /// player count without waiting for the periodic tick.
  void _announceNow() {
    _announce().catchError((_) {});
  }

  Future<void> stop() async {
    _announceTimer?.cancel();
    _announceTimer = null;
    for (final t in _graceTimers.values) {
      t.cancel();
    }
    _graceTimers.clear();
    // Tell the phones the room is gone, so they stop retrying.
    for (final s in _sockets.values) {
      try {
        s.add(
            jsonEncode({'t': 'closed', 'msg': 'L\'host ha chiuso la stanza'}));
      } catch (_) {}
    }
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await _udp?.close();
    _udp = null;
    for (final s in _sockets.values) {
      try {
        await s.close();
      } catch (_) {}
    }
    _sockets.clear();
    await _http?.close(force: true);
    _http = null;
    _headless = false;
    notifyListeners();
  }

  // ------------------------------------------------------------ transport ---

  Future<void> _handleRequest(HttpRequest req) async {
    if (!WebSocketTransformer.isUpgradeRequest(req)) {
      req.response
        ..statusCode = HttpStatus.ok
        ..write('PerUgo host — ${game.players.length} giocatori');
      await req.response.close();
      return;
    }
    final ws = await WebSocketTransformer.upgrade(req);
    handleSocket(ws);
  }

  /// Attaches an already upgraded WebSocket to this game. Used by the LAN HTTP
  /// entry point and by the online room server, so both modes speak the very
  /// same protocol.
  void handleSocket(WebSocket ws) {
    String? playerId;
    ws.listen((raw) {
      // A phone only ever sends short JSON: refuse anything huge instead of
      // decoding it.
      if (raw is! String || raw.length > maxFrameBytes) {
        try {
          ws.add(jsonEncode({'t': 'error', 'msg': 'Messaggio troppo grande'}));
          ws.close();
        } catch (_) {}
        return;
      }
      Map<String, dynamic> m;
      try {
        m = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        return;
      }
      final t = m['t'] as String?;
      try {
        switch (t) {
          case 'join':
            final id = _onJoin(ws, (m['name'] as String?)?.trim(),
                m['id'] as String?, m['token'] as String?);
            if (id == null) {
              ws.add(jsonEncode({
                't': 'error',
                'msg': 'Partita già iniziata o stanza piena'
              }));
              ws.close();
            } else {
              playerId = id;
            }
            break;
          case 'ping':
            ws.add(jsonEncode({'t': 'pong'}));
            break;
          default:
            if (playerId == null) return;
            _onAction(playerId!, m);
        }
      } catch (e) {
        // Log the real exception host-side; the phone gets a readable message.
        lastError = '$e';
        ws.add(jsonEncode({'t': 'error', 'msg': 'Azione non valida'}));
      }
    }, onDone: () {
      if (playerId != null) _onLeave(playerId!);
    }, onError: (_) {
      if (playerId != null) _onLeave(playerId!);
    });
  }

  String _newSeatToken() {
    final bytes = List<int>.generate(16, (_) => _tokenRng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String? _onJoin(
      WebSocket ws, String? name, String? requestedId, String? token) {
    // Reconnecting after a blip: the seat is still there, and the phone proves
    // it owns it with the token handed out when the seat was created.
    if (requestedId != null && game.phase != Phase.lobby) {
      final expected = _seatTokens[requestedId];
      if (expected == null || token == null || token != expected) return null;
      final seat = game.players.where((p) => p.id == requestedId).toList();
      if (seat.isNotEmpty && game.reconnectPlayer(requestedId)) {
        _graceTimers.remove(requestedId)?.cancel();
        _sockets[requestedId] = ws;
        ws.add(jsonEncode({
          't': 'joined',
          'you': requestedId,
          'token': expected,
          'owner': ownerId,
          'state': game.toViewFor(requestedId),
        }));
        _broadcast();
        return requestedId;
      }
      return null;
    }
    if (game.phase != Phase.lobby) return null;
    // An id is only reused when this phone already owns it (same token).
    String? wanted;
    if (requestedId != null && _seatTokens[requestedId] == token) {
      wanted = requestedId;
    }
    final id = wanted ?? 'p${DateTime.now().microsecondsSinceEpoch % 1000000}';
    final cleanName = (name ?? '').isEmpty ? 'Giocatore' : name!;
    if (!game.addPlayer(id, cleanName)) return null;
    final issued = _seatTokens[id] ??= _newSeatToken();
    // Online rooms have no local host device: whoever opens the room first
    // owns it and is the only one allowed to start the match.
    if (_headless && ownerId == null) ownerId = id;
    _sockets[id] = ws;
    ws.add(jsonEncode({
      't': 'joined',
      'you': id,
      'token': issued,
      'owner': ownerId,
      'state': game.toViewFor(id),
    }));
    _broadcast();
    _announceNow();
    return id;
  }

  void _onLeave(String id) {
    _sockets.remove(id);
    _ready.remove(id);
    if (ownerId == id) {
      // The room must stay startable: pass ownership to a phone still here.
      ownerId = _sockets.isEmpty ? null : _sockets.keys.first;
    }
    if (game.phase == Phase.lobby) {
      _seatTokens.remove(id);
      game.removePlayer(id);
      _announceNow();
    } else {
      // Keep the seat for a moment: the phone may only have locked its screen.
      game.disconnectPlayer(id);
      _graceTimers.remove(id)?.cancel();
      _graceTimers[id] = Timer(gracePeriod, () {
        _graceTimers.remove(id);
        if (_sockets.containsKey(id)) return; // it came back in time
        game.eliminatePlayer(id);
        _seatTokens.remove(id);
        _broadcast();
      });
    }
    _broadcast();
  }

  void _onAction(String playerId, Map<String, dynamic> m) {
    final t = m['t'] as String?;
    String? err;
    switch (t) {
      case 'bid':
        err = placeBid(playerId, Bid(m['qty'] as int, m['face'] as int));
        break;
      case 'dudo':
        err = callDudo(playerId);
        break;
      case 'calza':
        err = callCalza(playerId);
        break;
      case 'ready':
        markReady(playerId);
        return;
      case 'start':
        // Online rooms have no local host device: the room owner starts.
        if (ownerId != null && playerId == ownerId) {
          startGame();
        } else {
          err = 'Solo chi ha creato la stanza può iniziare';
        }
        break;
      case 'next':
        if (ownerId != null && playerId == ownerId) {
          forceNextRound();
        } else {
          err = 'Solo chi ha creato la stanza può forzare il round';
        }
        break;
      case 'restart':
        if (ownerId != null && playerId == ownerId) {
          if (game.phase != Phase.gameOver) {
            err = 'La partita non è ancora finita';
          } else {
            restart();
          }
        } else {
          err = 'Solo chi ha creato la stanza può ricominciare';
        }
        break;
      default:
        err = 'Azione sconosciuta';
    }
    if (err != null) {
      _sockets[playerId]?.add(jsonEncode({'t': 'error', 'msg': err}));
    }
  }

  void _broadcast() {
    final ready = _ready.toList();
    for (final e in _sockets.entries) {
      try {
        e.value.add(jsonEncode({
          't': 'state',
          'you': e.key,
          'owner': ownerId,
          'state': game.toViewFor(e.key),
          'ready': ready,
        }));
      } catch (_) {}
    }
    notifyListeners();
  }

  // ----------------------------------------------------------- game moves ---

  void startGame() {
    _ready.clear();
    _pruneGhosts();
    // A table below minPlayers cannot play.
    if (!game.canStart) {
      notifyListeners();
      return;
    }
    game.startGame(_rng);
    _broadcast();
  }

  /// Drops seats whose phone is gone: a new match must never wait for a device
  /// that is not connected any more.
  void _pruneGhosts() {
    final ghosts = game.players
        .where((p) => p.id != hostPlayerId && !_sockets.containsKey(p.id))
        .map((p) => p.id)
        .toList();
    for (final id in ghosts) {
      _graceTimers.remove(id)?.cancel();
      _ready.remove(id);
      game.kickPlayer(id);
    }
  }

  /// True while the room can still accept players.
  bool get acceptPlayers => game.phase == Phase.lobby;

  String? placeBid(String playerId, Bid bid) {
    final err = game.placeBid(playerId, bid);
    if (err == null) _broadcast();
    return err;
  }

  String? callDudo(String playerId) {
    final err = game.callDudo(playerId);
    if (err == null) {
      _ready.clear();
      _broadcast();
    }
    return err;
  }

  String? callCalza(String playerId) {
    final err = game.callCalza(playerId);
    if (err == null) {
      _ready.clear();
      _broadcast();
    }
    return err;
  }

  /// Everyone still in the game confirms the reveal; then the host starts the
  /// next round automatically.
  void markReady(String playerId) {
    if (game.phase != Phase.reveal) return;
    _ready.add(playerId);
    // Everyone still holding dice and online must confirm.
    final waiting = game.players
        .where((p) => p.playable && !p.id.startsWith('bot'))
        .map((p) => p.id)
        .where((id) => id == hostPlayerId || _sockets.containsKey(id))
        .toSet()
        .difference(_ready);
    if (waiting.isEmpty) {
      game.nextRound(_rng);
      _ready.clear();
    }
    _broadcast();
  }

  void forceNextRound() {
    if (game.phase != Phase.reveal) return;
    game.nextRound(_rng);
    _ready.clear();
    _broadcast();
  }

  void restart() {
    _ready.clear();
    _pruneGhosts();
    if (playersTooFew) {
      notifyListeners();
      return;
    }
    game.startGame(_rng);
    _broadcast();
  }

  /// After the ghost cleanup the table may be too small for another match.
  bool get playersTooFew => game.players.length < PerudoRules.minPlayers;
}
