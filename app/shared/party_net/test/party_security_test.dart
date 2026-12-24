import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:party_engine/party_engine.dart';
import 'package:party_net/party_net.dart';
import 'package:test/test.dart';

/// Minimal two-player game: one secret per seat, one action that bumps a
/// counter, match over at 4.
class DuelGame extends PartyGame {
  DuelGame({required super.rng}) : super(gameId: 'duel', seats: []);

  int counter = 0;
  final Map<String, String> secrets = {};

  @override
  String get title => 'Duel';
  @override
  int get minPlayers => 2;
  @override
  int get maxPlayers => 4;

  @override
  void deal() {
    phase = PartyPhase.playing;
    counter = 0;
    for (final s in seats) {
      secrets[s.id] = 's${rng.nextInt(1 << 30)}';
    }
  }

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase != PartyPhase.playing) return 'La partita non è in corso';
    final seat = seats.where((s) => s.id == playerId).firstOrNull;
    if (seat == null) return 'Giocatore sconosciuto';
    final others = seats.where((s) => s.id != playerId).toList();
    for (final o in others) {
      if (o.score == 1) return 'Non è il tuo turno';
    }
    if (name != 'bump') return 'Azione sconosciuta';
    counter++;
    seat.score = 1;
    for (final o in others) {
      o.score = 0;
    }
    if (counter >= 4) phase = PartyPhase.over;
    return null;
  }

  @override
  Map<String, dynamic> publicView() => {'counter': counter};

  @override
  Map<String, dynamic> privateView(String playerId) =>
      {'secret': secrets[playerId]};
}

/// A WebSocket with a buffered reader, so a test can await several messages.
class Sock {
  Sock(this.ws) {
    ws.listen((raw) {
      _in.add(jsonDecode(raw as String) as Map<String, dynamic>);
    }, onDone: _closed.complete);
  }

  final WebSocket ws;
  final _in = StreamController<Map<String, dynamic>>.broadcast();
  final _closed = Completer<void>();
  final _pending = <Map<String, dynamic>>[];
  final _waiters = <Completer<Map<String, dynamic>>>[];
  bool _wired = false;

  Future<Map<String, dynamic>> next() async {
    if (!_wired) {
      _wired = true;
      _in.stream.listen((m) {
        if (_waiters.isNotEmpty) {
          _waiters.removeAt(0).complete(m);
        } else {
          _pending.add(m);
        }
      });
    }
    if (_pending.isNotEmpty) return _pending.removeAt(0);
    final c = Completer<Map<String, dynamic>>();
    _waiters.add(c);
    return c.future.timeout(const Duration(seconds: 5));
  }

  Future<Map<String, dynamic>> nextOfType(String type) async {
    while (true) {
      final m = await next();
      if (m['t'] == type) return m;
    }
  }

  void send(Map<String, dynamic> m) => ws.add(jsonEncode(m));
  Future<void> close() async {
    await ws.close();
    await _closed.future.timeout(const Duration(seconds: 2), onTimeout: () {});
    await _in.close();
  }
}

void main() {
  group('party transport security', () {
    late PartyHost host;
    late HttpServer srv;

    setUp(() async {
      host = PartyHost(game: DuelGame(rng: Random(7)), gameName: 'Sec');
      host.announceEnabled = false;
      host.startHeadless();
      srv = await HttpServer.bind('127.0.0.1', 0);
      srv.listen((req) async {
        final ws = await WebSocketTransformer.upgrade(req);
        host.handleSocket(ws);
      });
    });

    tearDown(() async {
      await srv.close(force: true);
      await host.stop();
    });

    Future<Sock> open() async =>
        Sock(await WebSocket.connect('ws://127.0.0.1:${srv.port}/x'));

    test('a stranger cannot claim another seat, not even with the id', () async {
      final victim = await open();
      victim.send({'t': 'join', 'name': 'Anna'});
      final joined = await victim.nextOfType('joined');
      final seatId = joined['you'] as String;
      expect(joined['token'], isA<String>());

      // Second phone joins and starts the match so a seat has a secret.
      final other = await open();
      other.send({'t': 'join', 'name': 'Bruno'});
      await other.nextOfType('joined');
      host.startGame();
      await Future<void>.delayed(const Duration(milliseconds: 120));

      // Seat ids travel in every broadcast: they are not a credential.
      expect(jsonEncode(host.game.viewFor('nobody')).contains(seatId), isTrue);

      final attacker = await open();
      attacker.send({'t': 'join', 'id': seatId});
      final reply = await attacker.next();
      expect(reply['t'], 'error');
      expect(reply['msg'], 'Partita già iniziata o stanza piena');

      await victim.close();
      await other.close();
      await attacker.close();
    });

    test('the real owner reconnects with its token and gets its own view',
        () async {
      final a = await open();
      a.send({'t': 'join', 'name': 'Anna'});
      final joined = await a.nextOfType('joined');
      final seatId = joined['you'] as String;
      final token = joined['token'] as String;

      final b = await open();
      b.send({'t': 'join', 'name': 'Bruno'});
      await b.nextOfType('joined');
      host.startGame();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      // The phone drops, then comes back with id + token.
      await a.close();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final back = await open();
      back.send({'t': 'join', 'id': seatId, 'token': token});
      final reply = await back.nextOfType('joined');
      expect(reply['you'], seatId);
      expect(reply['token'], token);
      expect(jsonEncode(reply['state']['me']), contains('secret'));
      expect(host.game.seat(seatId)!.connected, isTrue);

      await back.close();
      await b.close();
    });

    test('a wrong token is refused like no token at all', () async {
      final a = await open();
      a.send({'t': 'join', 'name': 'Anna'});
      final joined = await a.nextOfType('joined');
      final seatId = joined['you'] as String;
      final b = await open();
      b.send({'t': 'join', 'name': 'Bruno'});
      await b.nextOfType('joined');
      host.startGame();
      await Future<void>.delayed(const Duration(milliseconds: 100));

      for (final bad in ['', 'deadbeef', '0' * 32]) {
        final atk = await open();
        atk.send({'t': 'join', 'id': seatId, 'token': bad});
        final reply = await atk.next();
        expect(reply['t'], 'error');
        await atk.close();
      }
      await a.close();
      await b.close();
    });

    test('an oversized frame is refused, not parsed', () async {
      final a = await open();
      a.send({'t': 'join', 'name': 'Anna'});
      await a.nextOfType('joined');
      a.send({
        't': 'intent',
        'name': 'bump',
        'args': {'pad': 'x' * (PartyHost.maxFrameBytes + 100)},
      });
      final reply = await a.nextOfType('error');
      expect(reply['t'], 'error');
      expect(reply['msg'], 'Messaggio troppo grande');
      await a.close();
    });

    test('a name is capped so one phone cannot inflate every broadcast',
        () async {
      final a = await open();
      a.send({'t': 'join', 'name': 'A' * 5000});
      await a.nextOfType('joined');
      expect(host.game.seats.first.name.length, PartyGame.maxNameLength);
      await a.close();
    });

    test('a guest cannot restart a match that is still running', () async {
      final a = await open();
      a.send({'t': 'join', 'name': 'Anna'});
      await a.nextOfType('joined');
      final b = await open();
      b.send({'t': 'join', 'name': 'Bruno'});
      await b.nextOfType('joined');
      host.startGame();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      host.applyIntent(host.game.seats.first.id, 'bump', const {});
      expect(host.game.publicView()['counter'], 1);

      // Bruno is not the owner of the room.
      b.send({'t': 'restart'});
      final reply = await b.nextOfType('error');
      expect(reply['msg'], 'Solo chi ha creato la stanza può ricominciare');
      expect(host.game.publicView()['counter'], 1);

      await a.close();
      await b.close();
    });

    test('a table below minPlayers is not dealt', () async {
      expect(host.game.seats, isEmpty);
      host.startGame();
      expect(host.game.phase, PartyPhase.lobby);
    });
  });

  test('the online service refuses a plain-http base url', () async {
    final c = PartyClient();
    final err = await c.connectOnline(
      baseUrl: 'http://game.example.com/party',
      name: 'Anna',
      gameId: 'duel',
    );
    expect(err, 'Il server deve usare https');
    expect(c.connected, isFalse);
  });
}
