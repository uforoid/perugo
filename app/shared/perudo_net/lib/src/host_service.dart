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
  RawDatagramSocket? _udp;
  StreamSubscription<RawSocketEvent>? _udpSub;
  Timer? _announceTimer;

  final Map<String, WebSocket> _sockets = {};
  final Set<String> _ready = {};
  final Map<String, Timer> _graceTimers = {};
  String? hostPlayerId;
  String? lastError;

  /// How long a phone may stay offline before it is eliminated from the match.
  Duration gracePeriod = const Duration(seconds: 45);
  List<String> localIps = [];
  bool announceEnabled = true;

  bool get isRunning => _http != null;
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

  Future<void> _startUdp() async {
    try {
      _udp = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4, discoveryPort,
          reuseAddress: true);
      _udp!.broadcastEnabled = true;
      _udpSub = _udp!.listen((event) {
        if (event != RawSocketEvent.read) return;
        try {
          Datagram? d;
          while ((d = _udp!.receive()) != null) {
            final msg = utf8.decode(d!.data, allowMalformed: true);
            if (msg.startsWith('$kMagic-DISCOVER')) {
              _replyTo(d.address, d.port);
            }
          }
        } catch (_) {
          // A malformed packet must never take the room down.
        }
      }, onError: (_) {
        // On BSD/macOS a failed broadcast is reported asynchronously on the
        // socket instead of being thrown: swallow it, discovery is best-effort.
      });
      await _announce();
    } catch (_) {
      // Discovery is best-effort: manual IP entry still works.
    }
  }

  List<int> _payload() => utf8.encode(announcePayload(
        host: '0.0.0.0',
        port: boundPort,
        gameName: gameName.replaceAll('|', ' '),
        players: game.players.length,
      ));

  void _replyTo(InternetAddress addr, int port) {
    final sock = _udp;
    if (sock == null) return;
    _safeSend(sock, _payload(), addr.address, port);
  }

  Future<void> _announce() async {
    final sock = _udp;
    if (sock == null || !announceEnabled) return;
    // A room that already started is not joinable: stop advertising it.
    if (game.phase != Phase.lobby) return;
    for (final t in await broadcastTargets()) {
      _safeSend(sock, _payload(), t, discoveryPort);
    }
  }

  /// Sends one datagram and never propagates a failure: on macOS/iOS a
  /// broadcast with no route raises asynchronously, and losing an
  /// announcement must not matter (the discovery reply still works).
  void _safeSend(
      RawDatagramSocket sock, List<int> data, String addr, int port) {
    try {
      sock.send(data, InternetAddress(addr), port);
    } catch (_) {}
  }

  /// Push an announcement right away (on join/leave) so other phones see the
  /// player count without waiting for the periodic tick.
  void _announceNow() {
    final sock = _udp;
    if (sock == null || !announceEnabled || game.phase != Phase.lobby) return;
    final payload = _payload();
    broadcastTargets().then((targets) {
      for (final t in targets) {
        _safeSend(sock, payload, t, discoveryPort);
      }
    }, onError: (_) {});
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
    await _udpSub?.cancel();
    _udpSub = null;
    _udp?.close();
    _udp = null;
    for (final s in _sockets.values) {
      try {
        await s.close();
      } catch (_) {}
    }
    _sockets.clear();
    await _http?.close(force: true);
    _http = null;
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
    String? playerId;
    ws.listen((raw) {
      Map<String, dynamic> m;
      try {
        m = jsonDecode(raw as String) as Map<String, dynamic>;
      } catch (_) {
        return;
      }
      final t = m['t'] as String?;
      try {
        switch (t) {
          case 'join':
            final id =
                _onJoin(ws, (m['name'] as String?)?.trim(), m['id'] as String?);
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
        ws.add(jsonEncode({'t': 'error', 'msg': '$e'}));
      }
    }, onDone: () {
      if (playerId != null) _onLeave(playerId!);
    }, onError: (_) {
      if (playerId != null) _onLeave(playerId!);
    });
  }

  String? _onJoin(WebSocket ws, String? name, String? requestedId) {
    // Reconnecting after a blip: the seat is still there.
    if (requestedId != null && game.phase != Phase.lobby) {
      final seat = game.players.where((p) => p.id == requestedId).toList();
      if (seat.isNotEmpty && game.reconnectPlayer(requestedId)) {
        _graceTimers.remove(requestedId)?.cancel();
        _sockets[requestedId] = ws;
        ws.add(jsonEncode({
          't': 'joined',
          'you': requestedId,
          'state': game.toViewFor(requestedId),
        }));
        _broadcast();
        return requestedId;
      }
      return null;
    }
    if (game.phase != Phase.lobby) return null;
    final id =
        requestedId ?? 'p${DateTime.now().microsecondsSinceEpoch % 1000000}';
    final cleanName = (name ?? '').isEmpty ? 'Giocatore' : name!;
    if (!game.addPlayer(id, cleanName)) return null;
    _sockets[id] = ws;
    ws.add(jsonEncode({'t': 'joined', 'you': id, 'state': game.toViewFor(id)}));
    _broadcast();
    _announceNow();
    return id;
  }

  void _onLeave(String id) {
    _sockets.remove(id);
    _ready.remove(id);
    if (game.phase == Phase.lobby) {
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
    game.startGame(_rng);
    _broadcast();
  }
}
