import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:perudo_net/perudo_net.dart' show MiniNotifier;

import 'party_protocol.dart';

/// A phone joined to a party game. LAN mode talks to a host phone, online mode
/// talks to the room server; both speak the same protocol — only the URL and
/// (online) the room code differ. Keeps the last redacted view and reconnects
/// automatically when the socket drops.
class PartyClient with MiniNotifier {
  PartyClient();

  WebSocket? _ws;
  StreamSubscription? _sub;
  String? myId;

  /// Secret handed to this seat by the host: without it a reconnect (or anyone
  /// else) cannot take the seat over.
  String? myToken;
  Map<String, dynamic>? _view;
  bool connected = false;
  String? lastError;
  String? hostLabel;

  /// Room code of the online match (null in LAN mode).
  String? roomCode;

  /// True when this phone created the online room, so it may start the match.
  bool isRoomOwner = false;

  /// Seat id of the player allowed to start the match (the room owner).
  String? ownerId;

  bool online = false;

  bool reconnecting = false;
  int reconnectAttempts = 0;
  static const int maxReconnectAttempts = 20;
  static const Duration reconnectDelay = Duration(seconds: 2);

  String? _url;
  String? _name;
  bool _wantConnected = false;
  Timer? _reconnectTimer;
  Completer<void>? _joinCompleter;

  /// The redacted view the host built for this player:
  /// {gameId, phase, phaseName, you, seats, public, me, minPlayers, maxPlayers,
  ///  canStart, canJoin}
  Map<String, dynamic>? get view => _view;

  Map<String, dynamic> get pub {
    final v = _view?['public'];
    return v is Map ? v.cast<String, dynamic>() : const {};
  }

  Map<String, dynamic> get me {
    final v = _view?['me'];
    return v is Map ? v.cast<String, dynamic>() : const {};
  }

  List<Map<String, dynamic>> get seats {
    final v = _view?['seats'];
    if (v is! List) return const [];
    return v
        .map((e) => (e as Map).cast<String, dynamic>())
        .toList(growable: false);
  }

  String get phase => '${_view?['phase'] ?? 'lobby'}';
  String get gameId => '${_view?['gameId'] ?? ''}';
  bool get canStart => _view?['canStart'] == true;
  bool get isOver => phase == 'over';

  // ----------------------------------------------------------- LAN connect ---

  Future<String?> connectLan(
    String host, {
    int port = kPartyGamePort,
    required String name,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (connected) await disconnect();
    _resetSeat();
    online = false;
    roomCode = null;
    isRoomOwner = false;
    _name = name;
    _url = 'ws://$host:$port';
    hostLabel = '$host:$port';
    try {
      return await _open(timeout);
    } catch (e) {
      lastError = 'Connessione fallita';
      await disconnect();
      notifyListeners();
      return lastError;
    }
  }

  // -------------------------------------------------------- online connect ---

  /// Creates a room (no [code]) for [gameId], or joins an existing one.
  Future<String?> connectOnline({
    String baseUrl = kPartyServerBaseUrl,
    required String name,
    String? code,
    String? gameId,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    if (connected) await disconnect();
    _resetSeat();
    online = true;
    _name = name;
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    // The online service is HTTPS only: a plain http base would let anyone on
    // the path read and rewrite a match.
    final loopback = base.startsWith('http://10.0.2.2') ||
        base.startsWith('http://127.0.0.1') ||
        base.startsWith('http://localhost');
    if (!base.startsWith('https://') && !kAllowInsecureOnline && !loopback) {
      lastError = 'Il server deve usare https';
      notifyListeners();
      return lastError;
    }
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final wanted = code?.trim().toUpperCase();
      final uri = wanted == null
          ? Uri.parse(
              '$base/room?game=${Uri.encodeQueryComponent(gameId ?? '')}')
          : Uri.parse('$base/room/$wanted');
      final req =
          wanted == null ? await client.postUrl(uri) : await client.getUrl(uri);
      final res = await req.close().timeout(timeout);
      final body = await res.transform(utf8.decoder).join();
      Map<String, dynamic> json = {};
      try {
        json = jsonDecode(body) as Map<String, dynamic>;
      } catch (_) {}
      if (res.statusCode >= 400) {
        lastError = _readable(json['error'] as String?, res.statusCode);
        notifyListeners();
        return lastError;
      }
      final got = json['code'] as String?;
      if (got == null || got.isEmpty) {
        lastError = 'Risposta inattesa dal server';
        notifyListeners();
        return lastError;
      }
      roomCode = got;
      isRoomOwner = wanted == null;
      final wsBase = base
          .replaceFirst('https://', 'wss://')
          .replaceFirst('http://', 'ws://');
      _url = '$wsBase/ws?code=$got';
      hostLabel = 'Online · $got';
      return await _open(timeout);
    } on TimeoutException {
      lastError = 'Server non raggiungibile (timeout)';
      notifyListeners();
      return lastError;
    } on HandshakeException {
      // A certificate problem is worth saying plainly: the phone is talking to
      // something that is not our server.
      lastError = 'Certificato del server non valido';
      notifyListeners();
      return lastError;
    } catch (e) {
      lastError = 'Connessione al server fallita';
      notifyListeners();
      return lastError;
    } finally {
      client.close(force: true);
    }
  }

  String _readable(String? fromServer, int status) {
    if (fromServer != null && fromServer.isNotEmpty) return fromServer;
    switch (status) {
      case 404:
        return 'Stanza non trovata';
      case 429:
        return 'Troppe richieste, riprova tra un minuto';
      case 503:
        return 'Server pieno, riprova più tardi';
      default:
        return 'Errore del server ($status)';
    }
  }

  // ------------------------------------------------------------- internals ---

  Future<String?> _open(Duration timeout) async {
    final url = _url;
    if (url == null) return lastError = 'Nessun indirizzo da contattare';
    _ws = await WebSocket.connect(url).timeout(timeout);
    _sub =
        _ws!.listen(_onMessage, onDone: _onClosed, onError: (_) => _onClosed());
    final joined = Completer<void>();
    _joinCompleter = joined;
    _ws!.add(jsonEncode(_joinMessage()));
    connected = true;
    lastError = null;
    await joined.future.timeout(timeout, onTimeout: () {});
    notifyListeners();
    if (myId == null) {
      lastError ??= 'Iscrizione rifiutata dall\'host';
      await disconnect();
      return lastError;
    }
    _wantConnected = true;
    return null;
  }

  void _resetSeat() {
    myId = null;
    myToken = null;
    _view = null;
    reconnectAttempts = 0;
    reconnecting = false;
  }

  Map<String, dynamic> _joinMessage() => {
        't': 'join',
        'name': _name ?? 'Giocatore',
        if (myId != null) 'id': myId,
        if (myToken != null) 'token': myToken,
      };

  void _onMessage(dynamic raw) {
    Map<String, dynamic> m;
    try {
      m = jsonDecode(raw as String) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (m['t']) {
      case 'joined':
        myId = m['you'] as String?;
        myToken = (m['token'] as String?) ?? myToken;
        _readOwner(m);
        _view = Map<String, dynamic>.from(m['state'] as Map);
        connected = true;
        reconnecting = false;
        reconnectAttempts = 0;
        lastError = null;
        _completeJoin();
        break;
      case 'state':
        _readOwner(m);
        _view = Map<String, dynamic>.from(m['state'] as Map);
        break;
      case 'error':
        lastError = m['msg'] as String?;
        if (reconnecting) {
          _wantConnected = false;
          reconnecting = false;
          _reconnectTimer?.cancel();
        }
        _completeJoin();
        break;
      case 'closed':
        _wantConnected = false;
        reconnecting = false;
        _reconnectTimer?.cancel();
        lastError = m['msg'] as String? ?? 'La stanza è stata chiusa';
        _completeJoin();
        break;
      case 'pong':
        break;
    }
    notifyListeners();
  }

  void _readOwner(Map<String, dynamic> m) {
    if (!m.containsKey('owner')) return;
    final owner = m['owner'] as String?;
    ownerId = owner;
    final mine = owner != null && owner == myId;
    if (mine != isRoomOwner) {
      isRoomOwner = mine;
      notifyListeners();
    }
  }

  void _completeJoin() {
    if (_joinCompleter != null && !_joinCompleter!.isCompleted) {
      _joinCompleter!.complete();
    }
  }

  void _onClosed() {
    connected = false;
    _completeJoin();
    if (_wantConnected && _url != null && myId != null) {
      reconnecting = true;
      lastError = 'Connessione persa: riconnessione in corso…';
      _scheduleReconnect();
    } else {
      lastError ??= 'Connessione con l\'host interrotta';
    }
    notifyListeners();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    if (reconnectAttempts >= maxReconnectAttempts) {
      reconnecting = false;
      lastError = 'Host non raggiungibile: partita persa';
      notifyListeners();
      return;
    }
    _reconnectTimer = Timer(reconnectDelay, _tryReconnect);
  }

  Future<void> _tryReconnect() async {
    if (!_wantConnected || _url == null) return;
    reconnectAttempts++;
    try {
      final ws =
          await WebSocket.connect(_url!).timeout(const Duration(seconds: 5));
      _ws = ws;
      _sub =
          ws.listen(_onMessage, onDone: _onClosed, onError: (_) => _onClosed());
      final joined = Completer<void>();
      _joinCompleter = joined;
      ws.add(jsonEncode(_joinMessage()));
      await joined.future.timeout(const Duration(seconds: 5), onTimeout: () {});
      if (!connected) {
        await _sub?.cancel();
        _sub = null;
        try {
          await ws.close();
        } catch (_) {}
        _scheduleReconnect();
      }
      notifyListeners();
    } catch (_) {
      _scheduleReconnect();
    }
  }

  // ---------------------------------------------------------------- moves ---

  void send(Map<String, dynamic> m) {
    try {
      _ws?.add(jsonEncode(m));
    } catch (_) {}
  }

  /// Sends one game action. The game validates it and answers with `error` if
  /// the move is not allowed.
  void intent(String name, [Map<String, dynamic>? args]) =>
      send({'t': 'intent', 'name': name, if (args != null) 'args': args});

  /// Ask the host to start the match (LAN host phone starts it locally).
  void startGame() => send({'t': 'start'});

  /// Ask for another match.
  void restartGame() => send({'t': 'restart'});

  Future<void> disconnect() async {
    _wantConnected = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    reconnecting = false;
    await _sub?.cancel();
    _sub = null;
    try {
      await _ws?.close();
    } catch (_) {}
    _ws = null;
    connected = false;
    notifyListeners();
  }
}
