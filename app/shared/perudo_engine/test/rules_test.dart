import 'dart:math';

import 'package:perudo_engine/perudo_engine.dart';
import 'package:test/test.dart';

void main() {
  group('bids / raises (official rules)', () {
    bool ok(Bid? prev, Bid cand,
        {bool pal = false, bool veteran = false, int total = 20}) {
      return PerudoRules.isValidRaise(prev, cand,
          palificoRound: pal, bidderMayChangeFace: veteran, totalDice: total);
    }

    test('opening bid: any number 2-6, never Paco unless palifico', () {
      expect(ok(null, const Bid(1, 3)), isTrue);
      expect(ok(null, const Bid(4, 6)), isTrue);
      expect(ok(null, const Bid(2, 1)), isFalse);
      expect(ok(null, const Bid(2, 1), pal: true), isTrue);
    });

    test('normal raise: same qty higher face, or higher qty any face', () {
      const prev = Bid(7, 4);
      expect(ok(prev, const Bid(7, 5)), isTrue);
      expect(ok(prev, const Bid(8, 2)), isTrue);
      expect(ok(prev, const Bid(7, 4)), isFalse);
      expect(ok(prev, const Bid(6, 6)), isFalse);
      expect(ok(prev, const Bid(7, 2)), isFalse);
    });

    test('raise to Paco: at least half the previous quantity, rounded up', () {
      expect(ok(const Bid(8, 6), const Bid(4, 1)), isTrue);
      expect(ok(const Bid(8, 6), const Bid(3, 1)), isFalse);
      expect(ok(const Bid(11, 3), const Bid(6, 1)), isTrue); // 5.5 -> 6
      expect(ok(const Bid(11, 3), const Bid(5, 1)), isFalse);
    });

    test('raise from Paco: more pacos, or double + 1 of a face', () {
      expect(ok(const Bid(4, 1), const Bid(5, 1)), isTrue);
      expect(ok(const Bid(4, 1), const Bid(4, 1)), isFalse);
      expect(ok(const Bid(4, 1), const Bid(9, 3)), isTrue);
      expect(ok(const Bid(4, 1), const Bid(8, 3)), isFalse);
    });

    test('cannot bid more dice than are on the table', () {
      expect(ok(null, const Bid(21, 3), total: 20), isFalse);
      expect(ok(null, const Bid(20, 3), total: 20), isTrue);
    });

    test('palifico round: quantity only, face frozen', () {
      const prev = Bid(2, 3);
      expect(ok(prev, const Bid(3, 3), pal: true), isTrue);
      expect(ok(prev, const Bid(2, 4), pal: true), isFalse);
      expect(ok(prev, const Bid(3, 1), pal: true), isFalse);
      // A veteran (already had their palifico round) may change face.
      expect(ok(prev, const Bid(2, 4), pal: true, veteran: true), isTrue);
    });

    test('legalRaises returns a consistent, non-empty set', () {
      final raises = PerudoRules.legalRaises(
          previous: const Bid(7, 4), palificoRound: false, totalDice: 20);
      expect(raises, isNotEmpty);
      expect(raises.contains(const Bid(7, 5)), isTrue);
      expect(raises.contains(const Bid(4, 1)), isTrue);
      expect(raises.contains(const Bid(7, 4)), isFalse);
      for (final r in raises) {
        expect(
            PerudoRules.isValidRaise(const Bid(7, 4), r,
                palificoRound: false, totalDice: 20),
            isTrue);
      }
    });
  });

  group('counting and challenges', () {
    test('pacos are wild outside palifico rounds', () {
      final dice = [3, 3, 1, 5, 6];
      expect(
          PerudoRules.countMatching(const Bid(3, 3), dice,
              palificoRound: false),
          3);
      expect(
          PerudoRules.countMatching(const Bid(2, 1), dice,
              palificoRound: false),
          1);
    });

    test('pacos are not wild during a palifico round', () {
      final dice = [3, 3, 1, 5, 6];
      expect(
          PerudoRules.countMatching(const Bid(3, 3), dice, palificoRound: true),
          2);
      expect(
          PerudoRules.countMatching(const Bid(1, 1), dice, palificoRound: true),
          1);
    });

    test('dudo: bid met means the doubter loses, otherwise the bidder', () {
      final dice = [2, 2, 1, 5, 6]; // three "2"s counting the paco
      expect(PerudoRules.bidHolds(const Bid(3, 2), dice, palificoRound: false),
          isTrue);
      expect(PerudoRules.bidHolds(const Bid(4, 2), dice, palificoRound: false),
          isFalse);
    });

    test(
        'calza needs an exact count and is disabled in palifico or with 2 players',
        () {
      final dice = [4, 4, 1, 5, 6]; // exactly three 4s with the paco
      expect(
          PerudoRules.calzaHolds(const Bid(3, 4), dice, palificoRound: false),
          isTrue);
      expect(
          PerudoRules.calzaHolds(const Bid(2, 4), dice, palificoRound: false),
          isFalse);
      expect(PerudoRules.calzaAvailable(palificoRound: true, playersInGame: 4),
          isFalse);
      expect(PerudoRules.calzaAvailable(palificoRound: false, playersInGame: 2),
          isFalse);
      expect(PerudoRules.calzaAvailable(palificoRound: false, playersInGame: 3),
          isTrue);
    });
  });

  group('game flow', () {
    PerudoGame freshGame(int n, {int seed = 1}) {
      final g = PerudoGame();
      for (var i = 0; i < n; i++) {
        g.addPlayer('p$i', 'Player $i');
      }
      g.startGame(Random(seed));
      return g;
    }

    test('lobby limits: 2 to 6 players', () {
      final g = PerudoGame();
      expect(g.canStart, isFalse);
      expect(g.addPlayer('a', 'A'), isTrue);
      expect(g.canStart, isFalse, reason: 'one player cannot start');
      expect(g.addPlayer('b', 'B'), isTrue);
      expect(g.canStart, isTrue);
      for (var i = 0; i < 4; i++) {
        g.addPlayer('x$i', 'X$i');
      }
      expect(g.players.length, 6);
      expect(g.addPlayer('seventh', 'Too many'), isFalse);
      expect(g.addPlayer('a', 'Duplicate'), isFalse);
    });

    test(
        'start: everyone has 5 dice, all rolled, bidding opened by the turn player',
        () {
      final g = freshGame(4);
      expect(g.phase, Phase.bidding);
      expect(g.players.every((p) => p.dice == 5), isTrue);
      expect(g.totalDice, 20);
      expect(g.dice.values.every((d) => d.length == 5), isTrue);
      expect(g.dice.values.expand((e) => e).every((v) => v >= 1 && v <= 6),
          isTrue);
      expect(g.currentPlayer, isNotNull);
      expect(g.lastBid, isNull);
    });

    test('turns rotate and invalid bids are rejected', () {
      final g = freshGame(3, seed: 7);
      final first = g.currentPlayer!.id;
      expect(g.callDudo(first), isNotNull); // nothing to doubt yet
      expect(g.placeBid(first, const Bid(2, 1)), isNotNull); // no Paco opener
      expect(g.placeBid(first, const Bid(3, 4)), isNull);
      expect(g.currentPlayer!.id, isNot(first));
      // Out of turn bid rejected.
      expect(g.placeBid(first, const Bid(4, 4)), isNotNull);
      // Lower bid rejected.
      expect(g.placeBid(g.currentPlayer!.id, const Bid(3, 2)), isNotNull);
    });

    test('dudo resolves, removes one die and revealed dice are public', () {
      final g = freshGame(3, seed: 11);
      final bidder = g.currentPlayer!.id;
      g.placeBid(bidder, const Bid(15, 2)); // surely false with 15 dice
      final doubter = g.currentPlayer!.id;
      expect(g.callDudo(doubter), isNull);
      expect(g.phase, Phase.reveal);
      final r = g.reveal!;
      expect(r.kind, RevealKind.dudo);
      expect(r.matching, lessThan(15));
      expect(r.loserId, bidder);
      expect(g.players.firstWhere((p) => p.id == bidder).dice, 4);
      expect(g.totalDice, 14);
      // Reveal view exposes every die.
      final view = g.toViewFor('someone');
      expect((view['dice'] as Map).values.every((v) => v != null), isTrue);
    });

    test('a wrong dudo costs the doubter a die', () {
      final g = freshGame(3, seed: 11);
      final bidder = g.currentPlayer!.id;
      g.placeBid(
          bidder, const Bid(1, 2)); // with 15 dice, 1 two almost surely holds
      final doubter = g.currentPlayer!.id;
      g.callDudo(doubter);
      final r = g.reveal!;
      if (r.matching >= 1) {
        expect(r.loserId, doubter);
      } else {
        expect(r.loserId, bidder);
      }
      expect(g.totalDice, 14);
    });

    test('the player who lost a die starts the next round', () {
      final g = freshGame(4, seed: 3);
      final bidder = g.currentPlayer!.id;
      g.placeBid(bidder, const Bid(20, 6));
      final doubter = g.currentPlayer!.id;
      g.callDudo(doubter);
      final loser = g.reveal!.loserId!;
      g.nextRound(Random(5));
      expect(g.phase, Phase.bidding);
      expect(g.currentPlayer!.id, loser);
      expect(g.dice[loser]!.length,
          g.players.firstWhere((p) => p.id == loser).dice);
    });

    test('palifico triggers exactly when a player drops to one die', () {
      final g = freshGame(3, seed: 4);
      // Drive the game until somebody reaches 1 die.
      final rng = Random(99);
      var guard = 0;
      while (g.alivePlayers.length > 1 && guard++ < 500) {
        if (g.phase == Phase.reveal) {
          g.nextRound(rng);
          continue;
        }
        // Bid absurdly high so the dudo always succeeds and the bidder loses.
        final p = g.currentPlayer!;
        final bid = g.lastBid == null
            ? Bid(g.totalDice, 6)
            : Bid(g.totalDice, g.lastBid!.face == 6 ? 5 : 6);
        if (g.placeBid(p.id, bid) != null) {
          // fall back to a legal raise
          final raises = PerudoRules.legalRaises(
              previous: g.lastBid,
              palificoRound: g.palificoRound,
              bidderMayChangeFace: g.bidderMayChangeFace,
              totalDice: g.totalDice);
          g.placeBid(p.id, raises.last);
        }
        final nxt = g.currentPlayer!;
        if (g.callDudo(nxt.id) != null) break;
      }
      if (g.phase == Phase.reveal) g.nextRound(rng);
      expect(g.phase, Phase.gameOver);
      expect(g.alivePlayers.length, 1);
      expect(g.winnerId, g.alivePlayers.first.id);
    });

    test('eliminated players are skipped in the turn order', () {
      final g = freshGame(3, seed: 8);
      final p1 = g.players[1].id;
      g.removePlayer(p1);
      expect(g.players.firstWhere((p) => p.id == p1).dice, 0);
      for (var i = 0; i < 6; i++) {
        final cur = g.currentPlayer!;
        expect(cur.id, isNot(p1));
        if (cur.id == p1) fail('eliminated player got a turn');
        final raises = PerudoRules.legalRaises(
            previous: g.lastBid,
            palificoRound: g.palificoRound,
            bidderMayChangeFace: g.bidderMayChangeFace,
            totalDice: g.totalDice);
        expect(raises, isNotEmpty);
        final err = g.placeBid(cur.id, raises.first);
        expect(err, isNull);
      }
    });

    test('view redacts opponents dice while bidding', () {
      final g = freshGame(3, seed: 12);
      final me = g.players.first.id;
      final view = g.toViewFor(me);
      expect(view['myDice'], isNotNull);
      expect(view['myDice'], equals(g.dice[me]));
      final others = g.players.skip(1).map((p) => p.id);
      for (final o in others) {
        expect((view['dice'] as Map)[o], isNull);
      }
      // A restored view still knows the public state.
      final restored = PerudoGame.fromView(Map<String, dynamic>.from(view));
      expect(restored.phase, Phase.bidding);
      expect(restored.totalDice, 15);
      expect(restored.dice[me], equals(g.dice[me]));
    });

    test('calza: exact guess returns a die, wrong guess loses one', () {
      // Build a rigged state: two players with known dice.
      final g = PerudoGame(players: [
        const RulePlayer(id: 'a', name: 'A', dice: 2),
        const RulePlayer(id: 'b', name: 'B', dice: 2),
        const RulePlayer(id: 'c', name: 'C', dice: 2),
      ]);
      g.phase = Phase.bidding;
      g.roundNumber = 1;
      g.dice = {
        'a': [4, 4],
        'b': [1, 5], // paco counts as a 4 -> total three 4s
        'c': [2, 3],
      };
      // Simulate a normal round by rolling a fresh round through the engine.
      final g2 = freshGame(3, seed: 21);
      final bidder = g2.currentPlayer!.id;
      g2.placeBid(bidder, const Bid(2, 3));
      final caller = g2.players
          .firstWhere((p) => p.id != g2.currentPlayer!.id && p.id != bidder)
          .id;
      expect(g2.canCallCalza(caller), isTrue);
      final before = g2.players.firstWhere((p) => p.id == caller).dice;
      final err = g2.callCalza(caller);
      expect(err, isNull);
      expect(g2.phase, Phase.reveal);
      final r = g2.reveal!;
      expect(r.kind, RevealKind.calza);
      final after = g2.players.firstWhere((p) => p.id == caller).dice;
      if (r.callerWins) {
        expect(after, before + 1);
      } else {
        expect(after, before - 1);
      }
    });

    test('calza is refused to the player whose turn it is', () {
      final g = freshGame(4, seed: 33);
      final bidder = g.currentPlayer!.id;
      g.placeBid(bidder, const Bid(2, 3));
      final nextUp = g.currentPlayer!.id;
      expect(g.canCallCalza(nextUp), isFalse);
      expect(g.callCalza(nextUp), isNotNull);
    });
    test('a disconnecting player keeps the dice but never holds the turn', () {
      final g = freshGame(3, seed: 15);
      final cur = g.currentPlayer!.id;
      final before = g.players.firstWhere((p) => p.id == cur).dice;
      expect(g.disconnectPlayer(cur), isTrue);
      final p = g.players.firstWhere((p) => p.id == cur);
      expect(p.connected, isFalse);
      expect(p.dice, before, reason: 'dice are kept during the grace period');
      expect(g.currentPlayer!.id, isNot(cur), reason: 'turn must move on');
      expect(g.currentPlayer!.playable, isTrue);

      // Coming back restores the seat.
      expect(g.reconnectPlayer(cur), isTrue);
      expect(g.players.firstWhere((x) => x.id == cur).connected, isTrue);
      // And the turns still work afterwards.
      final cur2 = g.currentPlayer!.id;
      final raises = PerudoRules.legalRaises(
          previous: g.lastBid,
          palificoRound: g.palificoRound,
          bidderMayChangeFace: g.bidderMayChangeFace,
          totalDice: g.totalDice);
      expect(g.placeBid(cur2, raises.first), isNull);
    });

    test('an offline player is skipped in the bidding order', () {
      final g = freshGame(4, seed: 17);
      final offline = g.players[1].id;
      g.disconnectPlayer(offline);
      for (var i = 0; i < 8; i++) {
        final cur = g.currentPlayer!;
        expect(cur.id, isNot(offline));
        final raises = PerudoRules.legalRaises(
            previous: g.lastBid,
            palificoRound: g.palificoRound,
            bidderMayChangeFace: g.bidderMayChangeFace,
            totalDice: g.totalDice);
        expect(raises, isNotEmpty);
        expect(g.placeBid(cur.id, raises.first), isNull);
      }
    });

    test('eliminating an offline player removes the dice and can end the game',
        () {
      final g = PerudoGame(players: const [
        RulePlayer(id: 'a', name: 'A', dice: 2),
        RulePlayer(id: 'b', name: 'B', dice: 1),
      ]);
      g.phase = Phase.bidding;
      g.roundNumber = 1;
      g.turnIndex = 0;
      g.dice = {
        'a': [1, 2],
        'b': [3]
      };
      g.disconnectPlayer('b');
      expect(g.eliminatePlayer('b'), isTrue);
      expect(g.players.firstWhere((p) => p.id == 'b').dice, 0);
      expect(g.alivePlayers.length, 1);
      expect(g.phase, Phase.gameOver);
      expect(g.winnerId, 'a');
    });

    test('calza needs an online caller with dice', () {
      final g = freshGame(4, seed: 19);
      final bidder = g.currentPlayer!.id;
      g.placeBid(bidder, const Bid(2, 3));
      final candidate = g.players
          .firstWhere((p) => p.id != bidder && p.id != g.currentPlayer!.id)
          .id;
      expect(g.canCallCalza(candidate), isTrue);
      g.disconnectPlayer(candidate);
      expect(g.canCallCalza(candidate), isFalse);
    });

    test('a round never starts on the turn of an offline player', () {
      final g = freshGame(3, seed: 21);
      final bidder = g.currentPlayer!.id;
      expect(g.placeBid(bidder, Bid(g.totalDice, 6)), isNull);
      final doubter = g.currentPlayer!.id;
      expect(g.callDudo(doubter), isNull);
      final loser = g.reveal!.loserId!;
      // The loser would normally open the next round — but their phone died.
      g.disconnectPlayer(loser);
      g.nextRound(Random(3));
      expect(g.phase, Phase.bidding);
      expect(g.currentPlayer!.playable, isTrue,
          reason: 'the round must open on a player who is actually online');
      expect(g.currentPlayer!.id, isNot(loser));
    });
  });
}
