// Headless Perudo client used to test a real device that hosts a match.
//
// Usage: dart run tool/bot_client.dart <host> <port> <name> [--auto]
//
// With --auto the bot bids (a small legal raise) and doubts on its own, so a
// real phone hosting the game can be driven through a whole round for testing.
import 'dart:async';
import 'dart:io';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_net/perudo_net.dart';

Future<void> main(List<String> args) async {
  if (args.length < 3) {
    stderr.writeln('usage: bot_client.dart <host> <port> <name> [--auto]');
    exit(64);
  }
  final host = args[0];
  final port = int.parse(args[1]);
  final name = args[2];
  final auto = args.contains('--auto');

  final client = ClientService();
  final err = await client.connect(host, port: port, name: name);
  if (err != null) {
    stderr.writeln('CONNECT FAILED: $err');
    exit(1);
  }
  stdout.writeln('JOINED as ${client.myId} ($name) on $host:$port');
  var lastKey = '';
  client.addListener(() {
    final g = client.game;
    if (g == null) return;
    final key =
        '${g.phase.name}#${g.roundNumber}#${g.totalDice}#${g.lastBid}#${g.turnIndex}';
    if (key == lastKey) return;
    lastKey = key;
    stdout.writeln('STATE phase=${g.phase.name} round=${g.roundNumber} '
        'dice=${g.totalDice} lastBid=${g.lastBid} turn=${g.currentPlayer?.name} '
        'myDice=${g.dice[client.myId]} winner=${g.winnerId}');

    if (!auto) return;
    final me = client.myId;
    switch (g.phase) {
      case Phase.bidding:
        if (g.currentPlayer?.id == me) {
          final raises = PerudoRules.legalRaises(
            previous: g.lastBid,
            palificoRound: g.palificoRound,
            bidderMayChangeFace: g.bidderMayChangeFaceFor(me),
            totalDice: g.totalDice,
          );
          if (raises.isEmpty) {
            client.callDudo();
          } else {
            final pick = raises.first;
            stdout.writeln('BOT bids $pick');
            client.placeBid(pick);
          }
        }
        break;
      case Phase.reveal:
        final alive = g.players.any((p) => p.id == me && p.dice > 0);
        if (alive) client.ready();
        break;
      default:
        break;
    }
  });

  // Keep the process alive until the socket dies or the user stops it.
  await Future.any([
    ProcessSignal.sigint.watch().first,
    Future<void>.delayed(const Duration(minutes: 20)),
  ]);
  await client.disconnect();
  exit(0);
}
