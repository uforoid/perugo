// Joins an existing online room and stays there, printing the state.
//
//   dart run tool/online_join.dart <code> [name] [baseUrl] [seconds]
//
// Used to drive a real match against a phone that opened the room.
import 'dart:async';
import 'dart:io';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_net/perudo_net.dart';
import 'package:perudo_protocol/perudo_protocol.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('uso: online_join.dart <code> [name] [baseUrl] [seconds]');
    exit(2);
  }
  final code = args[0].toUpperCase();
  final name = args.length > 1 ? args[1] : 'Guest';
  final base = args.length > 2 ? args[2] : kOnlineBaseUrl;
  final seconds = args.length > 3 ? int.parse(args[3]) : 60;

  final c = ClientService();
  final err = await c.connectOnline(baseUrl: base, name: name, code: code);
  if (err != null) {
    stderr.writeln('JOIN FAILED: $err');
    exit(1);
  }
  stdout.writeln('JOINED $code as ${c.myId} ($name) owner=${c.isRoomOwner}');
  stdout.flush();

  var last = '';
  final timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
    final g = c.game;
    if (g == null) return;
    final line = 'STATE phase=${g.phase.name} round=${g.roundNumber} '
        'dice=${g.totalDice} turn=${g.currentPlayer?.name} '
        'lastBid=${g.lastBid == null ? '-' : "${g.lastBid!.qty}x${g.lastBid!.face}"} '
        'winner=${g.winnerId}';
    if (line != last) {
      last = line;
      stdout.writeln(line);
      stdout.flush();
    }
    // Play when it is our turn.
    if (g.phase == Phase.bidding && g.currentPlayer?.id == c.myId) {
      final raises = PerudoRules.legalRaises(
        previous: g.lastBid,
        palificoRound: g.palificoRound,
        bidderMayChangeFace: g.bidderMayChangeFace,
        totalDice: g.totalDice,
      );
      if (raises.isEmpty) {
        c.callDudo();
      } else if (g.lastBid != null && g.lastBid!.qty >= g.totalDice - 1) {
        c.callDudo();
      } else {
        c.placeBid(raises.first);
      }
    }
    if (g.phase == Phase.reveal) c.ready();
  });

  await Future<void>.delayed(Duration(seconds: seconds));
  timer.cancel();
  await c.disconnect();
  stdout.writeln('bye');
  exit(0);
}
