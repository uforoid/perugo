import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

import 'notifier.dart';

/// A phone joined to a game: in LAN mode it talks to a host phone, in online
/// mode it talks to the room server. Both speak the same protocol — the only
/// difference is the URL and, online, the room code. Holds the last state
/// snapshot and transparently reconnects when the socket drops.
class ClientService with MiniNotifier {
  ClientService();

  WebSocket? _ws;
  StreamSubscription? _sub;
  String? myId;

  /// Secret handed to this seat by the host; needed to reclaim the seat.
  String? myToken;
  Map<String, dynamic>? _stateJson;
  bool connected = false;
  String? lastError;
  String? hostLabel;

  /// Room code of the online match (null in LAN mode).
  String? roomCode;

  /// True when this phone created the online room, so it may start the match.
  bool isRoomOwner = false;

  /// True while the match is served by the online room server.
  bool online = false;

  /// Players that already confirmed the reveal screen (sent by the host).
  Set<String> readyIds = {};

  /// True while we are trying to get back to the host.
  bool reconnecting = false;
  int reconnectAttempts = 0;
  static const int maxReconnectAttempts = 20;
  static const Duration reconnectDelay = Duration(seconds: 2);

  String? _url;
  String? _name;
  bool _wantConnected = false;
  Timer? _reconnectTimer;
  Completer<void>? _joinCompleter;

  Map<String, dynamic>? get stateJson => _stateJson;

  /// The redacted view of the game as the host sees it for this player.
  PerudoGame? get game => _stateJson == null
      ? null
      : PerudoGame.fromView(Map<String, dynamic>.from(_stateJson!));

  // ----------------------------------------------------------- LAN connect ---

  Future<String?> connect(
    String host, {
    int port = kGamePort,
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
      lastError = 'Connessione fallita: $e';
      await disconnect();
      notifyListeners();
      return lastError;
    }
  }

  // -------------------------------------------------------- online connect ---

  /// Creates a room ([code] null) or joins one on the room server.
  ///
  /// The HTTP call only reserves/looks up the code; the match itself runs over
  /// the WebSocket at `<baseUrl>/ws?code=XXXX`, exactly like a LAN host.
  Future<String?> connectOnline({
    String baseUrl = kOnlineBaseUrl,
    required String name,
    String? code,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    if (connected) await disconnect();
    _resetSeat();
    online = true;
    _name = name;
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final wanted = code?.trim().toUpperCase();
      final uri = wanted == null
          ? Uri.parse('$base/room')
          : Uri.parse('$base/room/$wanted');
      final req =
          wanted == null ? await client.postUrl(uri) : await client.getUrl(uri);
      if (wanted == null) req.headers.contentType = ContentType.json;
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
      hostLabel = 'PerUgo online · $got';
      return await _open(timeout);
    } on TimeoutException {
      lastError = 'Server non raggiungibile (timeout)';
      notifyListeners();
      return lastError;
    } catch (e) {
      lastError = 'Connessione al server fallita: $e';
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

  /// Opens the socket and completes the join handshake.
  Future<String?> _open(Duration timeout) async {
    final url = _url;
    if (url == null) return lastError = 'Nessun indirizzo da contattare';
    _ws = await WebSocket.connect(url).timeout(timeout);
    _sub =
        _ws!.listen(_onMessage, onDone: _onClosed, onError: (_) => _onClosed());
    // Wait for the host's answer so the caller knows if the join was refused.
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

  /// Forgets the previous seat: a stale player id would make the next host
  /// think we are asking to reclaim a seat in a game we never joined.
  void _resetSeat() {
    myId = null;
    _stateJson = null;
    readyIds = {};
    reconnectAttempts = 0;
    reconnecting = false;
  }

  /// Same message in both modes: the room code travels in the WebSocket URL.
  /// [id] asks the host for the seat we already had.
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
        _stateJson = Map<String, dynamic>.from(m['state'] as Map);
        // A (re)join succeeded: we are live again.
        connected = true;
        reconnecting = false;
        reconnectAttempts = 0;
        lastError = null;
        _completeJoin();
        break;
      case 'state':
        _readOwner(m);
        _stateJson = Map<String, dynamic>.from(m['state'] as Map);
        final r = m['ready'];
        if (r is List) {
          readyIds = r.map((e) => e.toString()).toSet();
        }
        break;
      case 'error':
        lastError = m['msg'] as String?;
        if (reconnecting) {
          // The host refused the rejoin (seat gone): stop hammering it.
          _wantConnected = false;
          reconnecting = false;
          _reconnectTimer?.cancel();
        }
        _completeJoin();
        break;
      case 'closed':
        // The host ended the room: no point in reconnecting.
        _wantConnected = false;
        reconnecting = false;
        _reconnectTimer?.cancel();
        lastError = m['msg'] as String? ?? 'L\'host ha chiuso la stanza';
        _completeJoin();
        break;
      case 'pong':
        break;
    }
    notifyListeners();
  }

  /// The server names the room owner; ownership can move if that phone leaves.
  void _readOwner(Map<String, dynamic> m) {
    if (!m.containsKey('owner')) return;
    final owner = m['owner'] as String?;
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
      // Ask for our old seat back.
      ws.add(jsonEncode(_joinMessage()));
      await joined.future.timeout(const Duration(seconds: 5), onTimeout: () {});
      if (!connected) {
        // Refused or timed out: try again later.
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

  void send(Map<String, dynamic> m) {
    try {
      _ws?.add(jsonEncode(m));
    } catch (_) {}
  }

  void placeBid(Bid bid) =>
      send({'t': 'bid', 'qty': bid.qty, 'face': bid.face});
  void callDudo() => send({'t': 'dudo'});
  void callCalza() => send({'t': 'calza'});
  void ready() => send({'t': 'ready'});

  /// Online only: the room owner starts the match on the server.
  void startGame() => send({'t': 'start'});

  /// Online only: the room owner starts another match.
  void restartGame() => send({'t': 'restart'});

  /// Online only: the room owner skips the reveal and moves to the next round.
  void forceNext() => send({'t': 'next'});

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
