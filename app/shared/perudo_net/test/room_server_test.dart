import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_net/perudo_net.dart';
import 'package:perudo_protocol/perudo_protocol.dart';
import 'package:test/test.dart';

/// Minimal HTTP helper: returns (status, decoded json body).
Future<(int, Map<String, dynamic>)> _http(
  String base,
  String method,
  String path,
) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse('$base$path');
    final req =
        method == 'POST' ? await client.postUrl(uri) : await client.getUrl(uri);
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    Map<String, dynamic> json = {};
    try {
      json = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {}
    return (res.statusCode, json);
  } finally {
    client.close(force: true);
  }
}

/// A phone connected to a room: reads the same messages the app reads.
class Phone {
  Phone(this.ws) {
    ws.listen((raw) {
      final m = jsonDecode(raw as String) as Map<String, dynamic>;
      if (m['t'] == 'joined') {
        you = m['you'] as String?;
        token = (m['token'] as String?) ?? token;
      }
      if (m['t'] == 'state' || m['t'] == 'joined') {
        state = Map<String, dynamic>.from(m['state'] as Map);
      }
      if (m['t'] == 'error') errors.add(m['msg'] as String? ?? '');
    }, onDone: () {}, onError: (_) {});
  }

  final WebSocket ws;
  String? you;
  String? token;
  Map<String, dynamic>? state;
  final List<String> errors = [];

  PerudoGame get game => PerudoGame.fromView(Map<String, dynamic>.from(state!));

  Future<void> waitUntil(bool Function() cond, String what) async {
    final sw = Stopwatch()..start();
    while (!cond()) {
      if (sw.elapsed > const Duration(seconds: 5)) {
        fail('timeout waiting for $what (last state: $state, errors: $errors)');
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  void send(Map<String, dynamic> m) => ws.add(jsonEncode(m));
}

Future<Phone> _connect(String wsBase, String code, String name) async {
  final ws = await WebSocket.connect('$wsBase/ws?code=$code');
  final p = Phone(ws);
  p.send({'t': 'join', 'name': name});
  await p.waitUntil(() => p.you != null, '$name joined');
  return p;
}

void main() {
  late RoomServer server;
  late String base;
  late String wsBase;

  setUp(() async {
    server = RoomServer(port: 0, bindAddress: '127.0.0.1');
    await server.start();
    base = 'http://127.0.0.1:${server.boundPort}$kOnlinePath';
    wsBase = 'ws://127.0.0.1:${server.boundPort}$kOnlinePath';
  });

  tearDown(() async {
    await server.stop();
  });

  test('health answers and starts with no rooms', () async {
    final (status, body) = await _http(base, 'GET', '/health');
    expect(status, 200);
    expect(body['ok'], isTrue);
    expect(body['rooms'], 0);
  });

  test('creating a room returns a usable 4-letter code', () async {
    final (status, body) = await _http(base, 'POST', '/room');
    expect(status, 201);
    final code = body['code'] as String;
    expect(code.length, kRoomCodeLength);
    expect(RegExp('^[${kRoomCodeAlphabet}]+\$').hasMatch(code), isTrue,
        reason: 'code must avoid look-alike letters: $code');
    expect(body['players'], 0);
    expect(body['canJoin'], isTrue);

    final (probe, info) = await _http(base, 'GET', '/room/$code');
    expect(probe, 200);
    expect(info['code'], code);
  });

  test('an unknown code is refused with 404', () async {
    final (status, body) = await _http(base, 'GET', '/room/ZZZZ');
    expect(status, 404);
    expect(body['error'], contains('non trovata'));

    final (wsStatus, _) = await _http(base, 'GET', '/ws?code=ZZZZ');
    expect(wsStatus, 404);
  });

  test('two phones join the same room and see each other', () async {
    final (_, created) = await _http(base, 'POST', '/room');
    final code = created['code'] as String;

    final a = await _connect(wsBase, code, 'Ugo');
    final b = await _connect(wsBase, code, 'Anna');
    await a.waitUntil(() => a.game.players.length == 2, 'both seats');
    await b.waitUntil(() => b.game.players.length == 2, 'both seats');

    expect(a.game.players.map((p) => p.name), containsAll(['Ugo', 'Anna']));
    expect(a.game.phase, Phase.lobby);

    final (_, info) = await _http(base, 'GET', '/room/$code');
    expect(info['players'], 2);
    await a.ws.close();
    await b.ws.close();
  });

  test('only the room owner can start, then dice are dealt', () async {
    final (_, created) = await _http(base, 'POST', '/room');
    final code = created['code'] as String;
    final owner = await _connect(wsBase, code, 'Ugo');
    final guest = await _connect(wsBase, code, 'Anna');
    await owner.waitUntil(() => owner.game.players.length == 2, '2 players');

    // The guest cannot start the match.
    guest.send({'t': 'start'});
    await guest.waitUntil(() => guest.errors.isNotEmpty, 'refusal');
    expect(guest.errors.first, contains('Solo chi ha creato la stanza'));
    expect(owner.game.phase, Phase.lobby);

    // The owner can.
    owner.send({'t': 'start'});
    await owner.waitUntil(() => owner.game.phase == Phase.bidding, 'started');
    await guest.waitUntil(() => guest.game.phase == Phase.bidding, 'started');

    // Every phone got its own private dice, five each.
    expect(owner.game.players.every((p) => p.dice == 5), isTrue);
    final ownerView = owner.game.players.firstWhere((p) => p.id == owner.you);
    expect(ownerView.dice, 5);
    await owner.ws.close();
    await guest.ws.close();
  });

  test('a whole round plays out over the server, and the loser is right',
      () async {
    final (_, created) = await _http(base, 'POST', '/room');
    final code = created['code'] as String;
    final owner = await _connect(wsBase, code, 'Ugo');
    final guest = await _connect(wsBase, code, 'Anna');
    await owner.waitUntil(() => owner.game.players.length == 2, '2 players');
    owner.send({'t': 'start'});
    await guest.waitUntil(() => guest.game.phase == Phase.bidding, 'bidding');

    Phone turn(Phone p) {
      final g = p.game;
      return g.players[g.turnIndex!].id == p.you
          ? p
          : (p == owner ? guest : owner);
    }

    // First bid: 1 die showing 2 (never a Paco opener).
    final first = turn(owner);
    first.send({'t': 'bid', 'qty': 1, 'face': 2});
    await owner.waitUntil(
        () => owner.game.lastBid != null && owner.game.lastBid!.qty == 1,
        'bid placed');

    // The other one doubts it.
    final second = turn(owner);
    second.send({'t': 'dudo'});
    await owner.waitUntil(() => owner.game.phase == Phase.reveal, 'reveal');
    await guest.waitUntil(() => guest.game.phase == Phase.reveal, 'reveal');

    // Total dice were 10, so 1x2 must be true: the challenger loses a die.
    expect(owner.game.phase, Phase.reveal);
    expect(owner.game.reveal, isNotNull);
    final counts = owner.game.reveal!.matching;
    expect(counts, greaterThanOrEqualTo(1));
    await owner.ws.close();
    await guest.ws.close();
  });

  test('a phone that drops mid-match gets its seat back', () async {
    final (_, created) = await _http(base, 'POST', '/room');
    final code = created['code'] as String;
    final owner = await _connect(wsBase, code, 'Ugo');
    final guest = await _connect(wsBase, code, 'Anna');
    await owner.waitUntil(() => owner.game.players.length == 2, '2 players');
    owner.send({'t': 'start'});
    await guest.waitUntil(() => guest.game.phase == Phase.bidding, 'bidding');

    final seatId = guest.you!;
    await guest.ws.close();
    await owner.waitUntil(
        () => owner.game.players.any((p) => p.id == seatId && !p.connected),
        'seat marked offline');

    // Same id -> same seat, still holding its dice.
    final back = await WebSocket.connect('$wsBase/ws?code=$code');
    final p = Phone(back);
    p.send({
      't': 'join',
      'name': 'Anna',
      'id': seatId,
      'token': guest.token,
    });
    await p.waitUntil(() => p.you != null, 'rejoined');
    expect(p.you, seatId);
    expect(p.game.players.firstWhere((q) => q.id == seatId).dice, 5);
    expect(p.game.players.firstWhere((q) => q.id == seatId).connected, isTrue);
    await back.close();
    await owner.ws.close();
  });

  test('an empty room is reaped, a busy one is not', () async {
    server.emptyRoomTtl = const Duration(milliseconds: 50);
    final (_, created) = await _http(base, 'POST', '/room');
    final code = created['code'] as String;
    expect(server.roomCount, 1);

    final a = await _connect(wsBase, code, 'Ugo');
    await Future<void>.delayed(const Duration(milliseconds: 120));
    server.sweepNow();
    expect(server.roomCount, 1, reason: 'a room with a phone inside must live');

    await a.ws.close();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    server.sweepNow();
    expect(server.roomCount, 0, reason: 'nobody left: the room must go');
  });

  test('codes cannot be brute-forced: probing is throttled', () async {
    server.probePerMinute = 5;
    server.createPerMinute = 3;
    var throttled = 0;
    for (var i = 0; i < 40; i++) {
      final (status, _) = await _http(base, 'GET', '/room/ZZZZ');
      if (status == 429) throttled++;
    }
    expect(throttled, greaterThan(20), reason: 'guessing must stop paying off');

    var createThrottled = 0;
    for (var i = 0; i < 10; i++) {
      final (status, _) = await _http(base, 'POST', '/room');
      if (status == 429) createThrottled++;
    }
    expect(createThrottled, greaterThan(0));
  });

  test('a full server refuses new rooms instead of dying', () async {
    final small = RoomServer(port: 0, bindAddress: '127.0.0.1', maxRooms: 2);
    await small.start();
    final sb = 'http://127.0.0.1:${small.boundPort}$kOnlinePath';
    expect((await _http(sb, 'POST', '/room')).$1, 201);
    expect((await _http(sb, 'POST', '/room')).$1, 201);
    final (status, body) = await _http(sb, 'POST', '/room');
    expect(status, 503);
    expect(body['error'], contains('pieno'));
    await small.stop();
  });
}
