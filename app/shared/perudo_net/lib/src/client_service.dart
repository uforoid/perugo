import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

import 'notifier.dart';

/// A phone joined to a host: holds the last state snapshot the host sent and
/// transparently reconnects when the socket drops (screen lock, wifi blip).
class ClientService with MiniNotifier {
  ClientService();

  WebSocket? _ws;
  StreamSubscription? _sub;
  String? myId;
  Map<String, dynamic>? _stateJson;
  bool connected = false;
  String? lastError;
  String? hostLabel;

  /// Players that already confirmed the reveal screen (sent by the host).
  Set<String> readyIds = {};

  /// True while we are trying to get back to the host.
  bool reconnecting = false;
  int reconnectAttempts = 0;
  static const int maxReconnectAttempts = 20;
  static const Duration reconnectDelay = Duration(seconds: 2);

  String? _host;
  int? _port;
  String? _name;
  bool _wantConnected = false;
  Timer? _reconnectTimer;
  Completer<void>? _joinCompleter;

  Map<String, dynamic>? get stateJson => _stateJson;

  /// The redacted view of the game as the host sees it for this player.
  PerudoGame? get game => _stateJson == null
      ? null
      : PerudoGame.fromView(Map<String, dynamic>.from(_stateJson!));

  Future<String?> connect(
    String host, {
    int port = kGamePort,
    required String name,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (connected) await disconnect();
    _host = host;
    _port = port;
    _name = name;
    try {
      _ws = await WebSocket.connect('ws://$host:$port').timeout(timeout);
      hostLabel = '$host:$port';
      _sub = _ws!
          .listen(_onMessage, onDone: _onClosed, onError: (_) => _onClosed());
      // Wait for the host's answer so the caller knows if the join was refused.
      final joined = Completer<void>();
      _joinCompleter = joined;
      _ws!.add(jsonEncode({'t': 'join', 'name': name}));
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
    } catch (e) {
      lastError = 'Connessione fallita: $e';
      await disconnect();
      notifyListeners();
      return lastError;
    }
  }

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
        _stateJson = Map<String, dynamic>.from(m['state'] as Map);
        // A (re)join succeeded: we are live again.
        connected = true;
        reconnecting = false;
        reconnectAttempts = 0;
        lastError = null;
        _completeJoin();
        break;
      case 'state':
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

  void _completeJoin() {
    if (_joinCompleter != null && !_joinCompleter!.isCompleted) {
      _joinCompleter!.complete();
    }
  }

  void _onClosed() {
    connected = false;
    _completeJoin();
    if (_wantConnected && _host != null && myId != null) {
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
    if (!_wantConnected || _host == null) return;
    reconnectAttempts++;
    try {
      final ws = await WebSocket.connect('ws://$_host:$_port')
          .timeout(const Duration(seconds: 5));
      _ws = ws;
      _sub =
          ws.listen(_onMessage, onDone: _onClosed, onError: (_) => _onClosed());
      final joined = Completer<void>();
      _joinCompleter = joined;
      // Ask for our old seat back.
      ws.add(
          jsonEncode({'t': 'join', 'name': _name ?? 'Giocatore', 'id': myId}));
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
