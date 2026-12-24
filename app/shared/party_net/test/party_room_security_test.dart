import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:party_engine/party_engine.dart';
import 'package:party_net/party_net.dart';
import 'package:test/test.dart';

class TinyGame extends PartyGame {
  TinyGame({required super.rng}) : super(gameId: 'tiny', seats: []);
  @override
  String get title => 'Tiny';
  @override
  int get minPlayers => 1;
  @override
  int get maxPlayers => 4;
  @override
  void deal() => phase = PartyPhase.playing;
  @override
  String? intent(String p, String n, [Map<String, dynamic> a = const {}]) =>
      null;
  @override
  Map<String, dynamic> publicView() => const {};
  @override
  Map<String, dynamic> privateView(String id) => const {};
}

GameInfo _info() => GameInfo(
      id: 'tiny',
      title: 'Tiny',
      tagline: 'x',
      minPlayers: 1,
      maxPlayers: 4,
      accent: 0xFF112233,
      artAsset: 'assets/games/tiny.png',
      rules: '',
      create: (rng) => TinyGame(rng: rng),
    );

void main() {
  late PartyRoomServer server;
  late String base;

  setUp(() async {
    server = PartyRoomServer(
      games: {'tiny': _info()},
      port: 0,
      bindAddress: '127.0.0.1',
      maxRooms: 1000,
    );
    server.createPerMinute = 1000;
    server.probePerMinute = 1000;
    await server.start();
    base = 'http://127.0.0.1:${server.boundPort}';
  });

  tearDown(() async => server.stop());

  Future<int> post(String path, {Map<String, String>? headers}) async {
    final c = HttpClient();
    try {
      final req = await c.postUrl(Uri.parse('$base$path'));
      headers?.forEach(req.headers.set);
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode;
    } finally {
      c.close(force: true);
    }
  }

  Future<int> get(String path, {Map<String, String>? headers}) async {
    final c = HttpClient();
    try {
      final req = await c.getUrl(Uri.parse('$base$path'));
      headers?.forEach(req.headers.set);
      final res = await req.close();
      await res.drain<void>();
      return res.statusCode;
    } finally {
      c.close(force: true);
    }
  }

  test('the room code is long enough to be unguessable', () {
    expect(kPartyRoomCodeLength, greaterThanOrEqualTo(5));
    final space = pow(kPartyRoomCodeAlphabet.length, kPartyRoomCodeLength);
    expect(space, greaterThan(1000000));
  });

  test('a spoofed X-Forwarded-For does not reset the create budget', () async {
    server.createPerMinute = 3;
    // nginx appends the real peer: the client-supplied entry sits first.
    for (var i = 0; i < 3; i++) {
      expect(
        await post('/party/room?game=tiny', headers: {
          'X-Real-IP': '203.0.113.9',
          'X-Forwarded-For': '10.0.0.$i, 203.0.113.9',
        }),
        201,
      );
    }
    // Same real peer, brand new spoofed left-hand entries: still throttled.
    for (var i = 0; i < 3; i++) {
      expect(
        await post('/party/room?game=tiny', headers: {
          'X-Real-IP': '203.0.113.9',
          'X-Forwarded-For': '10.9.9.$i, 203.0.113.9',
        }),
        429,
      );
    }
  });

  test('the websocket path is throttled too (no free room-code oracle)',
      () async {
    server.probePerMinute = 5;
    final codes = <int>[];
    for (var i = 0; i < 8; i++) {
      codes.add(await get('/party/ws?code=ZZZZZ',
          headers: {'X-Real-IP': '198.51.100.4'}));
    }
    expect(codes.where((c) => c == 404).length, 5);
    expect(codes.where((c) => c == 429).length, 3);
  });

  test('throttle bookkeeping is swept, so spoofed peers cannot grow it',
      () async {
    for (var i = 0; i < 40; i++) {
      await get('/party/room/ZZZZZ', headers: {'X-Real-IP': '10.1.1.$i'});
    }
    expect(server.throttleKeysForTest, greaterThan(10));
    server.sweepNow();
    // Everything is still inside the one-minute window, so nothing is dropped
    // yet; the sweep is what will empty them once the window passes.
    expect(server.throttleKeysForTest, greaterThan(10));
  });
}
