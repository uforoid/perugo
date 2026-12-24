import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:party_engine/party_engine.dart';
import 'package:perudo_net/perudo_net.dart'
    show MiniNotifier, UdpChannel, broadcastTargets, localIPv4s;

import 'party_protocol.dart';

/// The host device (LAN) or the room server (online) owns the authoritative
/// [PartyGame]: it answers discovery probes, serves the WebSocket channel and
/// broadcasts a redacted view to every phone.
///
/// The same class works for every game: it only speaks [PartyGame].
class PartyHost with MiniNotifier {
  PartyHost({
    required this.game,
    this.gameName = 'Party',
    this.gamePort = kPartyGamePort,
    this.discoveryPort = kPartyDiscoveryPort,
  });

  final PartyGame game;
  final String gameName;
  final int gamePort;
  final int discoveryPort;

  HttpServer? _http;
  UdpChannel? _udp;
  Timer? _announceTimer;
  Timer? _clock;

  final Map<String, WebSocket> _sockets = {};
  final Map<String, Timer> _graceTimers = {};

  /// Secret handed to a seat when it first joins. Reconnecting needs both the
  /// id and this token, so a stranger who reads the broadcast seat ids cannot
  /// take a seat over and see its private view.
  final Map<String, String> _seatTokens = {};
  final Random _tokenRng = Random.secure();

  String? hostPlayerId;
  String? lastError;

  /// Largest frame accepted from a phone. Anything bigger is closed: a single
  /// huge message would otherwise be parsed (and re-broadcast) whole.
  static const int maxFrameBytes = 64 * 1024;

  /// Player allowed to start a match when there is no local host device
  /// (online rooms: the phone that created the room).
  String? ownerId;

  bool _headless = false;

  /// How long a phone may stay offline before its seat is given up.
  Duration gracePeriod = const Duration(seconds: 45);

  List<String> localIps = [];
  bool announceEnabled = true;

  bool get isRunning => _http != null || _headless;
  bool get isHeadless => _headless;
  int get boundPort => _http?.port ?? gamePort;
  Map<String, WebSocket> get sockets => _sockets;

  // ------------------------------------------------------------- lifecycle ---

  /// LAN mode: binds the WebSocket port and starts announcing on the subnet.
  /// Pass [hostName] to seat the hosting phone itself as a player.
  Future<void> start({String? hostName}) async {
    if (isRunning) return;
    if (hostName != null && hostPlayerId == null) {
      if (game.addPlayer('host', hostName)) hostPlayerId = 'host';
    }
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
    lastError = null;
    _http!.listen(_handleRequest);
    await _startUdp();
    localIps = await localIPv4s();
    _announceTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _announce());
    _startClock();
    notifyListeners();
  }

  /// Online mode: owns the game but binds nothing; the room server hands over
  /// sockets through [handleSocket].
  void startHeadless() {
    if (isRunning) return;
    hostPlayerId = null;
    _headless = true;
    _startClock();
    notifyListeners();
  }

  void _startClock() {
    if (!game.usesClock) return;
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      game.tick(const Duration(seconds: 1));
      _broadcast();
    });
  }

  Future<void> _startUdp() async {
    final channel = UdpChannel(
      port: discoveryPort,
      onPacket: (d) {
        final msg = utf8.decode(d.data, allowMalformed: true);
        // Only a probe is a question. Answering anything else (our own
        // announcements, another game's packets) would ping-pong forever and
        // saturate the phone.
        final probe = msg == '$kPartyMagic-DISCOVER' ||
            msg == '$kPartyMagic-DISCOVER|${game.gameId}';
        if (probe) _replyTo(d.address.address, d.port);
      },
    );
    _udp = channel;
    await channel.open();
    await _announce();
  }

  List<int> _payload() => utf8.encode(partyAnnouncePayload(
        gameId: game.gameId,
        host: '0.0.0.0',
        port: boundPort,
        name: gameName.replaceAll('|', ' '),
        players: game.seats.length,
        maxPlayers: game.maxPlayers,
      ));

  void _replyTo(String address, int port) {
    // Never answer ourselves, whatever comes in.
    if (address == '127.0.0.1' && port == discoveryPort) return;
    _udp?.send(_payload(), address, port);
  }

  Future<void> _announce() async {
    final channel = _udp;
    if (channel == null || !announceEnabled || !channel.broadcastUsable) return;
    if (game.phase != PartyPhase.lobby) return;
    final payload = _payload();
    for (final t in await broadcastTargets()) {
      channel.send(payload, t, discoveryPort);
    }
  }

  void _announceNow() {
    _announce().catchError((_) {});
  }

  Future<void> stop() async {
    _announceTimer?.cancel();
    _announceTimer = null;
    _clock?.cancel();
    _clock = null;
    for (final t in _graceTimers.values) {
      t.cancel();
    }
    _graceTimers.clear();
    for (final s in _sockets.values) {
      try {
        s.add(jsonEncode({'t': 'closed', 'msg': 'La stanza è stata chiusa'}));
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
        ..write('${game.title} host — ${game.seats.length} giocatori');
      await req.response.close();
      return;
    }
    final ws = await WebSocketTransformer.upgrade(req);
    handleSocket(ws);
  }

  /// Attaches an already upgraded socket to this game. LAN and online both use
  /// this, so the two modes speak the very same protocol.
  void handleSocket(WebSocket ws) {
    String? playerId;
    ws.listen((raw) {
      // A phone speaks short JSON messages. Anything else is a client we do not
      // want to parse for it: drop the socket instead of buffering it.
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
          case 'start':
            if (playerId == null) return;
            if (!_canControl(playerId!)) {
              _error(playerId!, 'Solo chi ha creato la stanza può iniziare');
            } else {
              startGame();
            }
            break;
          case 'restart':
            if (playerId == null) return;
            if (!_canControl(playerId!)) {
              _error(
                  playerId!, 'Solo chi ha creato la stanza può ricominciare');
            } else if (game.phase != PartyPhase.over) {
              _error(playerId!, 'La partita non è ancora finita');
            } else {
              restart();
            }
            break;
          case 'intent':
            if (playerId == null) return;
            final name = m['name'] as String?;
            final args = <String, dynamic>{};
            final rawArgs = m['args'];
            if (rawArgs is Map) {
              rawArgs.forEach((k, v) => args['$k'] = v);
            }
            if (name == null) {
              _error(playerId!, 'Azione mancante');
            } else {
              applyIntent(playerId!, name, args);
            }
            break;
          default:
            if (playerId == null) return;
            _error(playerId!, 'Azione sconosciuta');
        }
      } catch (e) {
        // Never forward a raw Dart exception (it names internal types/paths):
        // log it host-side and tell the phone something a player can read.
        lastError = '$e';
        _error(playerId ?? '', 'Azione non valida');
      }
    }, onDone: () {
      if (playerId != null) _onLeave(playerId!);
    }, onError: (_) {
      if (playerId != null) _onLeave(playerId!);
    });
  }

  /// Who may start or restart: the room owner when there is one (online), else
  /// the device hosting the table (LAN). Any other phone is a guest.
  bool _canControl(String playerId) {
    final owner = ownerId ?? hostPlayerId;
    if (owner == null) return false;
    return playerId == owner;
  }

  void _error(String playerId, String msg) {
    _sockets[playerId]?.add(jsonEncode({'t': 'error', 'msg': msg}));
  }

  String _newSeatToken() {
    final bytes = List<int>.generate(16, (_) => _tokenRng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String? _onJoin(
      WebSocket ws, String? name, String? requestedId, String? token) {
    // Reconnecting after a blip: the seat is still there and the phone proves
    // it owns it with the token it was handed at join time.
    if (requestedId != null && game.phase != PartyPhase.lobby) {
      final expected = _seatTokens[requestedId];
      if (expected == null || token == null || token != expected) return null;
      if (game.seat(requestedId) != null && game.reconnectPlayer(requestedId)) {
        _graceTimers.remove(requestedId)?.cancel();
        _sockets[requestedId] = ws;
        ws.add(jsonEncode({
          't': 'joined',
          'you': requestedId,
          'token': expected,
          'owner': ownerId,
          'state': game.viewFor(requestedId),
        }));
        _broadcast();
        return requestedId;
      }
      return null;
    }
    if (game.phase != PartyPhase.lobby) return null;
    // A requested id is only honoured if this phone already owns that seat;
    // otherwise a fresh id is issued, so nobody can sit down as somebody else.
    String? wanted;
    if (requestedId != null && _seatTokens[requestedId] == token) {
      wanted = requestedId;
    }
    final id =
        wanted ?? 'p${DateTime.now().microsecondsSinceEpoch % 1000000}';
    if (!game.addPlayer(id, name ?? '')) return null;
    final issued = _seatTokens[id] ??= _newSeatToken();
    if (_headless && ownerId == null) ownerId = id;
    _sockets[id] = ws;
    ws.add(jsonEncode({
      't': 'joined',
      'you': id,
      'token': issued,
      'owner': ownerId,
      'state': game.viewFor(id),
    }));
    _broadcast();
    _announceNow();
    return id;
  }

  void _onLeave(String id) {
    _sockets.remove(id);
    if (ownerId == id) {
      ownerId = _sockets.isEmpty ? null : _sockets.keys.first;
    }
    if (game.phase == PartyPhase.lobby) {
      game.removePlayer(id);
      _seatTokens.remove(id);
      _announceNow();
    } else {
      game.disconnectPlayer(id);
      _graceTimers.remove(id)?.cancel();
      _graceTimers[id] = Timer(gracePeriod, () {
        _graceTimers.remove(id);
        if (_sockets.containsKey(id)) return; // it came back in time
        game.eliminate(id);
        _seatTokens.remove(id);
        _broadcast();
      });
    }
    _broadcast();
  }

  // ---------------------------------------------------------------- moves ---

  /// Applies one player intent. Returns the Italian error, or null on success.
  String? applyIntent(String playerId, String name, Map<String, dynamic> args) {
    final err = game.intent(playerId, name, args);
    if (err != null) {
      _error(playerId, err);
      return err;
    }
    _broadcast();
    return null;
  }

  void startGame() {
    _pruneGhosts();
    // A table below minPlayers cannot play: deal() would produce a broken match.
    if (!game.canStart) {
      notifyListeners();
      return;
    }
    game.deal();
    _broadcast();
  }

  void restart() {
    _pruneGhosts();
    if (seatsTooFew) {
      notifyListeners();
      return;
    }
    game.deal();
    _broadcast();
  }

  /// After the ghost cleanup the table may be too small to play again.
  bool get seatsTooFew => game.seats.length < game.minPlayers;

  /// Drops seats whose phone is gone: a new match must never wait for a device
  /// that is not connected any more.
  void _pruneGhosts() {
    final ghosts = game.seats
        .where((p) => p.id != hostPlayerId && !_sockets.containsKey(p.id))
        .map((p) => p.id)
        .toList();
    for (final id in ghosts) {
      _graceTimers.remove(id)?.cancel();
      _seatTokens.remove(id);
      game.kickPlayer(id);
    }
  }

  void _broadcast() {
    for (final e in _sockets.entries) {
      try {
        e.value.add(jsonEncode({
          't': 'state',
          'you': e.key,
          'owner': ownerId,
          'state': game.viewFor(e.key),
        }));
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Pushes a fresh state to everybody (used by tests after a direct mutation).
  void broadcastNow() => _broadcast();
}
