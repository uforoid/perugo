import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:party_engine/party_engine.dart';
import 'package:party_net/party_net.dart';
import 'package:test/test.dart';

/// A tiny game used only to exercise the transport: players alternate adding
/// one to a shared counter, and each one has a secret nobody else may see.
class DuelGame extends PartyGame {
  DuelGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'duel', seats: seats, rng: rng);

  int counter = 0;
  String? turn;
  final Map<String, int> secrets = {};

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
    turn = seats.first.id;
    secrets.clear();
    for (final s in seats) {
      s.score = 0;
      secrets[s.id] = rng.nextInt(1000);
    }
  }

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (name == 'restart') {
      deal();
      return null;
    }
    if (name != 'bump') return 'Azione sconosciuta';
    if (playerId != turn) return 'Non è il tuo turno';
    counter += 1;
    final idx = seats.indexWhere((s) => s.id == playerId);
    turn = seats[(idx + 1) % seats.length].id;
    if (counter >= 4) {
      phase = PartyPhase.over;
      turn = null;
    }
    return null;
  }

  @override
  Map<String, dynamic> publicView() => {
        'counter': counter,
        'turn': turn,
        'names': seats.map((s) => s.name).toList(growable: false),
      };

  @override
  Map<String, dynamic> privateView(String playerId) => {
        'secret': secrets[playerId],
      };
}

GameInfo _duelInfo() => GameInfo(
      id: 'duel',
      title: 'Duel',
      tagline: 'test game',
      minPlayers: 2,
      maxPlayers: 4,
      accent: 0xFF000000,
      artAsset: '',
      rules: '# Duel',
      create: (rng) => DuelGame(seats: [], rng: rng),
    );

Future<void> _settle([int ms = 250]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

Future<void> _waitUntil(bool Function() cond,
    {Duration timeout = const Duration(seconds: 6)}) async {
  final sw = Stopwatch()..start();
  while (!cond()) {
    if (sw.elapsed > timeout) fail('timeout waiting for condition');
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }
}

void main() {
  group('party transport — LAN host', () {
    late PartyHost host;

    setUp(() async {
      host = PartyHost(
        game: DuelGame(seats: [], rng: Random(3)),
        gameName: 'Duel LAN',
        gamePort: 47961,
        discoveryPort: 47962,
      );
      host.announceEnabled = false; // no broadcast in a container
      await host.start(hostName: 'Casa');
    });

    tearDown(() async {
      await host.stop();
    });

    test('a phone joins, sees only its own secret and can play', () async {
      final a = PartyClient();
      final err =
          await a.connectLan('127.0.0.1', port: host.boundPort, name: 'Anna');
      expect(err, isNull);
      expect(a.myId, isNotNull);
      expect(a.view, isNotNull);
      expect(a.seats.map((s) => s['name']).toList(), contains('Anna'));

      final b = PartyClient();
      expect(
          await b.connectLan('127.0.0.1', port: host.boundPort, name: 'Bruno'),
          isNull);
      await _waitUntil(() => a.seats.length == 3);

      // A guest may not start a LAN match: only the hosting device.
      a.startGame();
      await _settle(150);
      expect(a.lastError, 'Solo chi ha creato la stanza può iniziare');
      host.startGame();
      await _waitUntil(() => a.phase == 'playing');
      await _waitUntil(() => a.me['secret'] != null && b.me['secret'] != null);

      // Nobody sees another player's secret over the wire.
      expect(a.me['secret'], isNot(b.me['secret']));
      expect(a.view.toString().contains('${b.me['secret']}|'), isFalse);
      expect(a.pub['counter'], 0);

      // The host phone (seat 'host') moves first, so Anna is out of turn.
      a.intent('bump');
      await _settle(150);
      expect(a.lastError, 'Non è il tuo turno');
      expect(a.pub['counter'], 0);
    });

    test('the match runs to the end over the socket', () async {
      final a = PartyClient();
      await a.connectLan('127.0.0.1', port: host.boundPort, name: 'Anna');
      host.startGame();
      await _waitUntil(() => a.phase == 'playing');
      // host, Anna, host, Anna -> 4 bumps end the match
      for (var i = 0; i < 4; i++) {
        final turn = a.pub['turn'];
        if (turn == a.myId) {
          a.intent('bump');
        } else {
          host.applyIntent('host', 'bump', const {});
        }
        await _settle(90);
      }
      await _waitUntil(() => a.phase == 'over');
      expect(a.pub['counter'], 4);
      await a.disconnect();
    });
  });

  group('party transport — online room server', () {
    late PartyRoomServer server;

    setUp(() async {
      server = PartyRoomServer(
        games: {'duel': _duelInfo()},
        port: 47971,
      );
      await server.start();
    });

    tearDown(() async {
      await server.stop();
    });

    test('health lists the catalogue and the live rooms', () async {
      final res = await PartyClient().connectOnline(
          baseUrl: 'http://127.0.0.1:${server.boundPort}/party',
          name: 'Anna',
          gameId: 'duel');
      expect(res, isNull);
      expect(server.roomCount, 1);
      expect(server.rooms.first.gameId, 'duel');
    });

    test('an unknown game is refused', () async {
      final res = await PartyClient().connectOnline(
          baseUrl: 'http://127.0.0.1:${server.boundPort}/party',
          name: 'Anna',
          gameId: 'nope');
      expect(res, isNotNull);
    });

    test('owner creates, guest joins with the code, owner starts', () async {
      final base = 'http://127.0.0.1:${server.boundPort}/party';
      final owner = PartyClient();
      expect(
          await owner.connectOnline(baseUrl: base, name: 'Ugo', gameId: 'duel'),
          isNull);
      final code = owner.roomCode!;
      expect(code.length, kPartyRoomCodeLength);
      expect(owner.isRoomOwner, isTrue);

      final guest = PartyClient();
      expect(
          await guest.connectOnline(baseUrl: base, name: 'Giulia', code: code),
          isNull);
      expect(guest.isRoomOwner, isFalse);
      await _waitUntil(() => owner.seats.length == 2);

      // A guest cannot start the match.
      guest.startGame();
      await _settle(200);
      expect(guest.lastError, contains('Solo chi ha creato la stanza'));
      expect(owner.phase, 'lobby');

      owner.startGame();
      await _waitUntil(() => owner.phase == 'playing');
      expect(guest.phase, 'playing');
      expect(owner.me['secret'], isNot(guest.me['secret']));
      await owner.disconnect();
      await guest.disconnect();
    });

    test('a bad code is answered with 404 and an Italian message', () async {
      final res = await PartyClient().connectOnline(
          baseUrl: 'http://127.0.0.1:${server.boundPort}/party',
          name: 'Ugo',
          code: 'ZZZZ');
      expect(res, 'stanza non trovata');
    });

    test('an empty room is reaped after the TTL', () async {
      final base = 'http://127.0.0.1:${server.boundPort}/party';
      final c = PartyClient();
      await c.connectOnline(baseUrl: base, name: 'Ugo', gameId: 'duel');
      await c.disconnect();
      await _settle(150);
      server.emptyRoomTtl = Duration.zero;
      server.sweepNow();
      expect(server.roomCount, 0);
    });
  });

  group('party discovery packets', () {
    test(
        'a host answers a probe and ignores announcements (no broadcast storm)',
        () async {
      final host = PartyHost(
        game: DuelGame(seats: [], rng: Random(5)),
        gameName: 'Duel LAN',
        gamePort: 47981,
        discoveryPort: 47982,
      );
      host.announceEnabled = false; // no periodic broadcasts in the test
      await host.start(hostName: 'Casa');

      // The scanning phone: an ephemeral port, so answers come straight to us.
      final phone =
          await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      final heard = <String>[];
      phone.listen((e) {
        if (e != RawSocketEvent.read) return;
        final d = phone.receive();
        if (d != null) heard.add(utf8.decode(d.data, allowMalformed: true));
      });
      final to = InternetAddress.loopbackIPv4;
      final port = host.discoveryPort;

      // 1. An announcement payload (what the host itself broadcasts) must not
      //    be answered — answering it would loop forever and burn the phone.
      phone.send(
          utf8.encode(partyAnnouncePayload(
            gameId: 'duel',
            host: '0.0.0.0',
            port: 47981,
            name: 'Duel LAN',
            players: 1,
            maxPlayers: 4,
          )),
          to,
          port);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(heard, isEmpty,
          reason: 'an announcement must not trigger a reply');

      // 2. A real probe is answered.
      phone.send(utf8.encode('$kPartyMagic-DISCOVER|duel'), to, port);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(heard.any((m) => m.startsWith('$kPartyMagic|duel|')), isTrue,
          reason: 'a probe must be answered');

      phone.close();
      await host.stop();
    });
  });
}
