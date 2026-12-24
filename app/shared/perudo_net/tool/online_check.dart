// Plays a whole PerUgo match against a running room server, using the same
// ClientService the app uses. Verifies TLS, nginx, the room code and the rules
// in one go.
//
//   dart run tool/online_check.dart [baseUrl] [players]
//   default baseUrl: https://perugo-uforoid.ddns.net/perudo
import 'dart:io';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_net/perudo_net.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty ? args[0] : kOnlineBaseUrl;
  final n = args.length > 1 ? int.parse(args[1]) : 2;
  stdout.writeln('== online check against $base ($n giocatori)');

  final clients = <ClientService>[];

  // 1. owner creates the room
  final owner = ClientService();
  final err = await owner.connectOnline(baseUrl: base, name: 'Ugo');
  if (err != null) {
    stderr.writeln('FAIL creazione stanza: $err');
    exit(1);
  }
  final code = owner.roomCode!;
  clients.add(owner);
  stdout.writeln('room created: $code (owner=${owner.isRoomOwner})');
  if (!owner.isRoomOwner) {
    stderr.writeln('FAIL the creator must be the room owner');
    exit(1);
  }

  // 2. the others join with the code
  for (var i = 1; i < n; i++) {
    final c = ClientService();
    final e = await c.connectOnline(baseUrl: base, name: 'Gioc$i', code: code);
    if (e != null) {
      stderr.writeln('FAIL join $i: $e');
      exit(1);
    }
    if (c.isRoomOwner) {
      stderr.writeln('FAIL a guest must not be the room owner');
      exit(1);
    }
    clients.add(c);
  }
  await _settle();
  stdout.writeln('players in room: ${owner.game!.players.length} '
      '(${owner.game!.players.map((p) => p.name).join(", ")})');

  // 3. only the owner may start: try as a guest first
  final guest = clients[1];
  guest.startGame();
  await _settle();
  if (guest.lastError == null || !guest.lastError!.contains('Solo chi')) {
    stderr.writeln('FAIL a guest was allowed to start '
        '(error=${guest.lastError}, phase=${guest.game!.phase})');
    exit(1);
  }
  stdout.writeln('guest start refused: "${guest.lastError}"');
  guest.lastError = null;

  owner.startGame();
  await _waitUntil(() => owner.game!.phase == Phase.bidding, 'bidding');
  stdout.writeln('match started: round=${owner.game!.roundNumber} '
      'dice=${owner.game!.totalDice}');

  // 4. play to the end
  var actions = 0;
  final sw = Stopwatch()..start();
  while (owner.game!.phase != Phase.gameOver) {
    if (sw.elapsed > const Duration(seconds: 60)) {
      stderr.writeln('FAIL match did not finish in 60s '
          '(phase=${owner.game!.phase} round=${owner.game!.roundNumber})');
      exit(1);
    }
    final g = owner.game!;
    if (g.phase == Phase.reveal) {
      for (final c in clients) {
        if (c.game!.players.any((p) => p.id == c.myId && p.dice > 0)) {
          c.ready();
        }
      }
      await _settle(const Duration(milliseconds: 120));
      continue;
    }
    final turnId = g.players[g.turnIndex!].id;
    final actor = clients.firstWhere((c) => c.myId == turnId);
    final me = actor.myId!;
    final myDice = g.dice[me] ?? const <int>[];
    // Play the obvious move: if the bid is clearly false, doubt it; otherwise
    // raise the quantity. Deterministic, so the run is reproducible.
    final bid = g.lastBid;
    if (bid != null) {
      final mine = bid.face == 1
          ? myDice.where((d) => d == 1).length
          : myDice.where((d) => d == bid.face || d == 1).length;
      final claim = bid.face == 1 ? bid.qty : bid.qty;
      if (mine < claim - (g.totalDice / 3).floor() || bid.qty > g.totalDice) {
        actor.callDudo();
        actions++;
        await _settle(const Duration(milliseconds: 120));
        continue;
      }
      final raises = PerudoRules.legalRaises(
        previous: bid,
        palificoRound: g.palificoRound,
        bidderMayChangeFace: g.bidderMayChangeFace,
        totalDice: g.totalDice,
      );
      if (raises.isEmpty) {
        actor.callDudo();
      } else {
        actor.placeBid(raises.first);
      }
    } else {
      final raises = PerudoRules.legalRaises(
        previous: null,
        palificoRound: g.palificoRound,
        totalDice: g.totalDice,
      );
      actor.placeBid(raises.isNotEmpty ? raises.first : const Bid(1, 2));
    }
    actions++;
    await _settle(const Duration(milliseconds: 120));
  }

  final g = owner.game!;
  stdout.writeln('MATCH OVER after $actions actions in '
      '${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)}s — '
      'rounds=${g.roundNumber} winner=${g.winnerId}');
  final winner = g.players.firstWhere((p) => p.id == g.winnerId);
  stdout.writeln('winner name: ${winner.name}');

  // Every phone must agree on the winner: they all read the same server state.
  for (final c in clients) {
    if (c.game!.winnerId != g.winnerId) {
      stderr.writeln('FAIL client ${c.myId} disagrees on the winner '
          '(${c.game!.winnerId} vs ${g.winnerId})');
      exit(1);
    }
  }
  stdout.writeln('all ${clients.length} clients agree on the winner');

  // 5. owner restarts, everyone back in the lobby
  owner.restartGame();
  await _waitUntil(() => owner.game!.phase == Phase.bidding, 'restart');
  stdout.writeln('restart ok: round=${owner.game!.roundNumber}');

  for (final c in clients) {
    await c.disconnect();
  }
  stdout.writeln('OK');
  exit(0);
}

Future<void> _settle([Duration d = const Duration(milliseconds: 250)]) =>
    Future<void>.delayed(d);

Future<void> _waitUntil(bool Function() cond, String what,
    {Duration timeout = const Duration(seconds: 8)}) async {
  final sw = Stopwatch()..start();
  while (!cond()) {
    if (sw.elapsed > timeout) {
      stderr.writeln('FAIL timeout waiting for $what');
      exit(1);
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
