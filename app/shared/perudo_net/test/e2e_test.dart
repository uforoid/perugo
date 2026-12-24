import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_net/perudo_net.dart';
import 'package:test/test.dart';

/// Host factory for tests: announcements are switched off because a broadcast
/// may be unroutable on the machine running the tests (CI macOS runners), while
/// the probe/reply discovery path still works.
HostService _host({
  String gameName = 'PerUgo',
  int gamePort = 0,
  int discoveryPort = 0,
}) {
  final h = HostService(
      gameName: gameName, gamePort: gamePort, discoveryPort: discoveryPort);
  h.announceEnabled = false;
  return h;
}

/// Minimal client used to drive the real WebSocket protocol in tests.
class TestClient {
  TestClient(this.ws, this.name);

  final WebSocket ws;
  final String name;
  String? you;

  /// Secret the host hands to this seat; a reconnect must send it back.
  String? token;
  Map<String, dynamic>? state;
  String? lastError;
  final List<String> errors = [];
  bool closed = false;

  static Future<TestClient> connect(String host, int port, String name,
      {String? id, String? token}) async {
    final ws = await WebSocket.connect('ws://$host:$port');
    final c = TestClient(ws, name);
    ws.listen(c._onData, onDone: () => c.closed = true);
    ws.add(jsonEncode({
      't': 'join',
      'name': name,
      if (id != null) 'id': id,
      if (token != null) 'token': token,
    }));
    await c.waitUntil(() => c.you != null, 'join');
    return c;
  }

  void _onData(dynamic raw) {
    final m = jsonDecode(raw as String) as Map<String, dynamic>;
    switch (m['t']) {
      case 'joined':
        you = m['you'] as String;
        token = (m['token'] as String?) ?? token;
        state = Map<String, dynamic>.from(m['state'] as Map);
        break;
      case 'state':
        state = Map<String, dynamic>.from(m['state'] as Map);
        break;
      case 'error':
        lastError = m['msg'] as String?;
        errors.add(lastError ?? '');
        break;
    }
  }

  Future<void> waitUntil(bool Function() cond, String what,
      {Duration timeout = const Duration(seconds: 5)}) async {
    final sw = Stopwatch()..start();
    while (!cond()) {
      if (sw.elapsed > timeout) {
        fail('Timeout waiting for $what (client $name, errors: $errors)');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  void bid(int qty, int face) =>
      ws.add(jsonEncode({'t': 'bid', 'qty': qty, 'face': face}));
  void dudo() => ws.add(jsonEncode({'t': 'dudo'}));
  void calza() => ws.add(jsonEncode({'t': 'calza'}));
  void ready() => ws.add(jsonEncode({'t': 'ready'}));

  PerudoGame get view => PerudoGame.fromView(Map<String, dynamic>.from(state!));

  Future<void> close() async => ws.close();
}

void main() {
  group('LAN discovery', () {
    test('a client finds the host on the local network', () async {
      const dPort = 47911;
      final host = _host(
        gameName: 'Test Room',
        gamePort: 0,
        discoveryPort: dPort,
      );
      await host.start(hostName: 'HostUgo');
      expect(host.isRunning, isTrue);

      final disc = DiscoveryService();
      // Loopback-only probing: broadcasting is exercised by the dedicated test
      // below, and on a machine with no route it can take the socket down.
      disc.broadcastProbe = false;
      await disc.start(port: dPort, retry: const Duration(milliseconds: 300));
      await Future<void>.delayed(const Duration(seconds: 2));

      final found = disc.hosts;
      expect(found, isNotEmpty, reason: 'no host announced on UDP $dPort');
      final h = found.first;
      expect(h.gameName, 'Test Room');
      expect(h.port, host.boundPort);
      expect(h.players, 1);

      await disc.dispose();
      await host.stop();
    });

    test('discovery still answers when broadcasts cannot be sent', () async {
      // Some machines (CI macOS runners) cannot route a broadcast at all: the
      // probe/reply path must keep working and no error may escape.
      const dPort = 47940;
      final host = HostService(
          gameName: 'Announce test', gamePort: 0, discoveryPort: dPort);
      host.announceEnabled = true;
      await host.start(hostName: 'Ugo');

      final disc = DiscoveryService();
      await disc.start(port: dPort, retry: const Duration(milliseconds: 300));
      // Give the channel time to notice a dead broadcast and re-bind itself.
      final sw = Stopwatch()..start();
      while (disc.hosts.isEmpty && sw.elapsed < const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      expect(disc.hosts, isNotEmpty,
          reason:
              'the probe/reply discovery must survive unroutable broadcasts');
      expect(disc.hosts.first.gameName, 'Announce test');

      await disc.dispose();
      await host.stop();
    });

    test('a second player can join over the discovered address', () async {
      const dPort = 47912;
      final host =
          _host(gameName: 'Join Room', gamePort: 0, discoveryPort: dPort);
      await host.start(hostName: 'HostUgo');

      final disc = DiscoveryService();
      disc.broadcastProbe = false;
      await disc.start(port: dPort, retry: const Duration(milliseconds: 300));
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(disc.hosts, isNotEmpty);
      final target = disc.hosts.first;

      final c = await TestClient.connect(target.host, target.port, 'Anna');
      expect(c.you, isNotNull);
      await c.waitUntil(
          () => c.state!['players'].length == 2, 'lobby with 2 players');
      expect(c.view.players.map((p) => p.name), contains('Anna'));

      await c.close();
      await disc.dispose();
      await host.stop();
    });
  });

  group('full multiplayer game over real sockets', () {
    test('4 devices play a complete game to a winner', () async {
      const dPort = 47913;
      final host = _host(
        gameName: 'Partita E2E',
        gamePort: 0,
        discoveryPort: dPort,
      );
      await host.start(hostName: 'HostUgo');

      final clients = <TestClient>[];
      for (final n in ['Anna', 'Marco', 'Giulia']) {
        clients.add(await TestClient.connect('127.0.0.1', host.boundPort, n));
      }
      await clients.last.waitUntil(
          () => clients.last.state!['players'].length == 4,
          'lobby with 4 players');
      expect(host.game.players.length, 4);

      // ---- redaction check: a client must not see other players' dice ----
      host.startGame();
      await clients.first.waitUntil(
          () => clients.first.state!['phase'] == 'bidding', 'game started');
      final view = clients.first.view;
      final myId = clients.first.you!;
      expect(view.dice[myId], isNotNull);
      expect(view.dice[myId]!.length, 5);
      for (final p in view.players.where((p) => p.id != myId)) {
        expect(view.dice[p.id], isNull, reason: 'leaked dice of ${p.name}');
      }

      // ---- out-of-turn actions are rejected by the host ----
      final notTurn =
          clients.where((c) => c.you != host.game.currentPlayer!.id).toList();
      notTurn.first.bid(3, 4);
      await notTurn.first.waitUntil(
          () => notTurn.first.errors.isNotEmpty, 'out-of-turn error');

      // ---- play the whole match ----
      var guard = 0;
      var roundsSeen = 0;
      while (host.game.phase != Phase.gameOver && guard++ < 4000) {
        if (host.game.phase == Phase.reveal) {
          roundsSeen++;
          // everybody confirms the reveal
          host.markReady(host.hostPlayerId!);
          for (final c in clients) {
            final g = c.view;
            final alive = g.players.any((p) => p.id == c.you && p.dice > 0);
            if (alive) c.ready();
          }
          // wait for the next round to be dealt
          final sw = Stopwatch()..start();
          while (host.game.phase == Phase.reveal &&
              sw.elapsed < const Duration(seconds: 5)) {
            host.forceNextRound();
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
          continue;
        }
        if (host.game.phase != Phase.bidding) break;

        final cur = host.game.currentPlayer!;
        // bid: the biggest legal raise keeps rounds short
        final raises = PerudoRules.legalRaises(
          previous: host.game.lastBid,
          palificoRound: host.game.palificoRound,
          bidderMayChangeFace: host.game.bidderMayChangeFace,
          totalDice: host.game.totalDice,
        );
        final bid = raises.last;
        if (cur.id == host.hostPlayerId) {
          expect(host.placeBid(cur.id, bid), isNull);
        } else {
          final c = clients.firstWhere((c) => c.you == cur.id);
          final before = host.game.lastBid;
          c.bid(bid.qty, bid.face);
          final sw = Stopwatch()..start();
          while (host.game.lastBid == before &&
              sw.elapsed < const Duration(seconds: 5)) {
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
        }
        if (host.game.phase != Phase.bidding) break;

        // the next player doubts
        final doubter = host.game.currentPlayer!;
        if (doubter.id == host.hostPlayerId) {
          host.callDudo(doubter.id);
        } else {
          final c = clients.firstWhere((c) => c.you == doubter.id);
          c.dudo();
          final sw = Stopwatch()..start();
          while (host.game.phase == Phase.bidding &&
              sw.elapsed < const Duration(seconds: 5)) {
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
        }
        expect(host.game.phase, Phase.reveal);
        // every client received the full reveal (all dice visible)
        for (final c in clients) {
          await c.waitUntil(
              () => c.state!['phase'] == 'reveal', 'reveal broadcast');
        }
        final revealView = clients.first.state!;
        expect(
          (revealView['dice'] as Map).values.every((v) => v != null),
          isTrue,
          reason: 'reveal must expose every die',
        );
      }

      expect(host.game.phase, Phase.gameOver,
          reason: 'game did not finish in $guard steps');
      expect(host.game.alivePlayers.length, 1);
      expect(host.game.winnerId, isNotNull);
      expect(roundsSeen, greaterThan(1));

      // clients see the same winner
      await clients.first.waitUntil(
          () => clients.first.state!['phase'] == 'gameOver',
          'game over broadcast');
      expect(clients.first.state!['winnerId'], host.game.winnerId);

      for (final c in clients) {
        await c.close();
      }
      await host.stop();
    });

    test('a phone that drops keeps its seat for the grace period, then is out',
        () async {
      const dPort = 47914;
      final host =
          _host(gameName: 'Drop test', gamePort: 0, discoveryPort: dPort);
      host.gracePeriod = const Duration(seconds: 2);
      await host.start(hostName: 'HostUgo');
      final a = await TestClient.connect('127.0.0.1', host.boundPort, 'Anna');
      final b = await TestClient.connect('127.0.0.1', host.boundPort, 'Marco');
      await b.waitUntil(() => b.state!['players'].length == 3, '3 players');
      host.startGame();
      await b.waitUntil(() => b.state!['phase'] == 'bidding', 'started');

      final droppedId = a.you!;
      await a.close();
      // During the grace period the seat is still there but flagged offline.
      await b.waitUntil(
        () =>
            host.game.players.firstWhere((p) => p.id == droppedId).connected ==
            false,
        'server marks the player offline',
      );
      expect(host.game.players.firstWhere((p) => p.id == droppedId).dice, 5);
      expect(host.game.alivePlayers.length, 3);
      // The turn never sticks on the offline player.
      expect(host.game.currentPlayer!.id, isNot(droppedId));

      // Grace expires: eliminated, but the match goes on for the others.
      await b.waitUntil(
        () => host.game.players.firstWhere((p) => p.id == droppedId).dice == 0,
        'server eliminates the player after the grace period',
        timeout: const Duration(seconds: 8),
      );
      expect(host.game.alivePlayers.length, 2);
      await b.waitUntil(() => b.state!['phase'] == 'bidding', 'still bidding');
      await b.close();
      await host.stop();
    });

    test('restarting a match drops seats whose phone is gone', () async {
      const dPort = 47919;
      final host =
          _host(gameName: 'Ghost test', gamePort: 0, discoveryPort: dPort);
      host.gracePeriod = const Duration(seconds: 3);
      await host.start(hostName: 'Ugo');
      final a = await TestClient.connect('127.0.0.1', host.boundPort, 'Anna');
      final b = await TestClient.connect('127.0.0.1', host.boundPort, 'Marco');
      await b.waitUntil(() => b.state!['players'].length == 3, '3 players');
      host.startGame();
      await b.waitUntil(() => b.state!['phase'] == 'bidding', 'started');

      final goneId = a.you!;
      await a.close();
      await Future<void>.delayed(const Duration(milliseconds: 400));

      // A brand new match must not include the phone that is not there.
      host.restart();
      expect(host.game.players.any((p) => p.id == goneId), isFalse,
          reason: 'the missing phone must be dropped from the table');
      expect(host.game.players.length, 2);
      expect(host.game.players.every((p) => p.connected), isTrue);
      expect(host.game.phase, Phase.bidding);
      expect(host.game.currentPlayer!.playable, isTrue);
      expect(host.game.totalDice, 10);

      await b.close();
      await host.stop();
    });

    test('a phone that reconnects within the grace period keeps playing',
        () async {
      const dPort = 47916;
      final host =
          _host(gameName: 'Rejoin test', gamePort: 0, discoveryPort: dPort);
      host.gracePeriod = const Duration(seconds: 5);
      await host.start(hostName: 'HostUgo');
      final a = await TestClient.connect('127.0.0.1', host.boundPort, 'Anna');
      final b = await TestClient.connect('127.0.0.1', host.boundPort, 'Marco');
      await b.waitUntil(() => b.state!['players'].length == 3, '3 players');
      host.startGame();
      await b.waitUntil(() => b.state!['phase'] == 'bidding', 'started');

      final seatId = a.you!;
      await a.close();
      await b.waitUntil(
        () =>
            host.game.players.firstWhere((p) => p.id == seatId).connected ==
            false,
        'player marked offline',
      );

      // Same id, new socket: the seat and the dice come back.
      final again = await TestClient.connect(
          '127.0.0.1', host.boundPort, 'Anna',
          id: seatId,
          token: a.token);
      expect(again.you, seatId);
      await b.waitUntil(
        () =>
            host.game.players.firstWhere((p) => p.id == seatId).connected ==
            true,
        'player back online',
      );
      expect(host.game.players.firstWhere((p) => p.id == seatId).dice, 5);
      expect(again.view.dice[seatId], isNotNull,
          reason: 'still gets its own dice');

      // It is still a full player: bidding works over the new socket.
      if (host.game.currentPlayer!.id == seatId) {
        again.bid(2, 3);
        final sw = Stopwatch()..start();
        while (host.game.lastBid == null &&
            sw.elapsed < const Duration(seconds: 3)) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(host.game.lastBid, isNotNull,
            reason: 'rejoined player could not bid');
      }

      await again.close();
      await b.close();
      await host.stop();
    });

    test('calza over the wire: the caller gains or loses a die', () async {
      const dPort = 47915;
      final host =
          _host(gameName: 'Calza test', gamePort: 0, discoveryPort: dPort);
      await host.start(hostName: 'HostUgo');
      final a = await TestClient.connect('127.0.0.1', host.boundPort, 'Anna');
      final b = await TestClient.connect('127.0.0.1', host.boundPort, 'Marco');
      await b.waitUntil(() => b.state!['players'].length == 3, '3 players');
      host.startGame();
      await a.waitUntil(() => a.state!['phase'] == 'bidding', 'started');

      // Whoever is not on turn may call calza right after a bid.
      final cur = host.game.currentPlayer!;
      if (cur.id == host.hostPlayerId) {
        host.placeBid(cur.id, const Bid(2, 3));
      } else {
        final c = a.you == cur.id ? a : b;
        c.bid(2, 3);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final caller = host.game.players.firstWhere(
          (p) => p.id != cur.id && p.id != host.game.currentPlayer!.id);
      final before = caller.dice;
      if (caller.id == host.hostPlayerId) {
        host.callCalza(caller.id);
      } else {
        final c = caller.id == a.you ? a : b;
        c.calza();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(host.game.phase, Phase.reveal);
      expect(host.game.reveal!.kind, RevealKind.calza);
      final after = host.game.players.firstWhere((p) => p.id == caller.id).dice;
      if (host.game.reveal!.callerWins) {
        expect(after, before + 1);
      } else {
        expect(after, before - 1);
      }
      await a.close();
      await b.close();
      await host.stop();
    });
    test('a second room on the same hotspot takes the next free port',
        () async {
      final a =
          _host(gameName: 'Room A', gamePort: 47930, discoveryPort: 47931);
      final b =
          _host(gameName: 'Room B', gamePort: 47930, discoveryPort: 47932);
      await a.start(hostName: 'Ugo');
      await b.start(hostName: 'Anna');
      expect(a.boundPort, 47930);
      expect(b.boundPort, 47931, reason: 'the busy port must be skipped');
      expect(b.lastError, isNull);

      final c = await TestClient.connect('127.0.0.1', b.boundPort, 'Marco');
      await c.waitUntil(() => c.state!['players'].length == 2, 'joined room B');
      expect(c.view.players.map((p) => p.name), contains('Marco'));
      await c.close();
      await a.stop();
      await b.stop();
    });

    test('closing the room tells the phones and stops their retry loop',
        () async {
      const dPort = 47917;
      final host =
          _host(gameName: 'Close test', gamePort: 0, discoveryPort: dPort);
      await host.start(hostName: 'HostUgo');
      final client = ClientService();
      expect(
          await client.connect('127.0.0.1', port: host.boundPort, name: 'Anna'),
          isNull);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(client.connected, isTrue);

      await host.stop();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(client.lastError, contains('chiuso'),
          reason: 'the client should be told the room is gone');
      expect(client.reconnecting, isFalse,
          reason: 'no point retrying a room that closed');
      await client.disconnect();
    });

    test('the client reconnects by itself after a socket blip', () async {
      const dPort = 47918;
      final host =
          _host(gameName: 'Blip test', gamePort: 0, discoveryPort: dPort);
      host.gracePeriod = const Duration(seconds: 8);
      await host.start(hostName: 'HostUgo');
      final client = ClientService();
      expect(
          await client.connect('127.0.0.1', port: host.boundPort, name: 'Anna'),
          isNull);
      final seat = client.myId!;
      host.startGame();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(client.game!.phase, Phase.bidding);

      // Server-side drop: the phone sees the socket die.
      await host.sockets[seat]!.close();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(
          host.game.players.firstWhere((p) => p.id == seat).connected, isFalse);

      // ClientService retries on its own and asks for the same seat back.
      final sw = Stopwatch()..start();
      while (!client.connected && sw.elapsed < const Duration(seconds: 10)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(client.connected, isTrue, reason: 'client did not reconnect');
      expect(client.myId, seat, reason: 'must keep the same seat');
      expect(
          host.game.players.firstWhere((p) => p.id == seat).connected, isTrue);
      expect(client.reconnecting, isFalse);
      await client.disconnect();
      await host.stop();
    });
  });
}
