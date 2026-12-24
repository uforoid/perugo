import 'dart:convert';
import 'dart:math';

import 'package:game_skull/skull.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

SkullGame _table(int n) {
  final g = SkullGame(seats: [], rng: Random(7));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Places one disc for [who], choosing the skull only when nothing else is left.
String? _placeSafe(SkullGame g, String who) {
  final discs = g.privateView(who)['discs'] as List;
  final hand = discs.where((d) => d['onTable'] == false).toList();
  final flower = hand.where((d) => d['face'] == 'flower').toList();
  final pick = flower.isNotEmpty ? flower.first : (hand.isEmpty ? null : hand.first);
  if (pick == null) return 'nessun disco';
  return g.intent(who, 'place', {'id': pick['id']});
}

void main() {
  group('Skull & Roses — setup', () {
    test('deal gives 4 coasters each and a first turn', () {
      final g = _table(3);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'placing');
      expect(g.round, 1);
      expect(g.turn, 'p0');
      for (var i = 0; i < 3; i++) {
        final discs = g.privateView('p$i')['discs'] as List;
        expect(discs.length, 4);
        expect(discs.where((d) => d['face'] == 'skull').length, 1);
        expect(discs.where((d) => d['face'] == 'flower').length, 3);
      }
      expect(g.publicView()['tableCount'], 0);
    });

    test('nobody can act before the match starts', () {
      final g = _table(3);
      expect(g.intent('p0', 'place', {'id': 'p0:f1'}), 'La partita non è ancora iniziata');
    });

    test('only the player in turn may place', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'place', {'id': 'p1:f1'}), 'Non è il tuo turno');
      expect(g.intent('p0', 'place', {'id': 'p0:f1'}), isNull);
      expect(g.publicView()['tableCount'], 1);
      expect(g.turn, 'p1');
    });

    test('a coaster cannot be placed twice', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:f1'});
      g.intent('p1', 'place', {'id': 'p1:f1'});
      g.intent('p2', 'place', {'id': 'p2:f1'});
      // p0 has f1 on the table already
      expect(g.intent('p0', 'place', {'id': 'p0:f1'}), 'Questo disco è già sul tavolo');
    });
  });

  group('Skull & Roses — bidding', () {
    test('cannot open a bid without a coaster on the table', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'bid', {'qty': 1}), 'Devi prima posare un disco');
    });

    test('bid cannot exceed the coasters on the table', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:f1'}); // 1 on table
      expect(g.intent('p1', 'place', {'id': 'p1:f1'}), isNull);
      g.intent('p2', 'place', {'id': 'p2:f1'}); // 3 on table
      expect(g.intent('p0', 'bid', {'qty': 4}), contains('solo 3 dischi'));
      expect(g.intent('p0', 'bid', {'qty': 0}), 'Devi offrire almeno 1');
    });

    test('a raise must beat the previous bid and the bidder starts the flips',
        () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:f1'});
      g.intent('p1', 'place', {'id': 'p1:f1'});
      g.intent('p2', 'place', {'id': 'p2:f1'});
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      expect(g.sub, 'bidding');
      expect(g.turn, 'p1');
      // p1 raises to 2
      expect(g.intent('p1', 'bid', {'qty': 2}), isNull);
      expect(g.publicView()['bid'], 2);
      expect(g.publicView()['bidder'], 'p1');
      expect(g.turn, 'p2');
      // p2 passes, p0 passes -> p1 must flip
      expect(g.intent('p2', 'pass'), isNull);
      expect(g.turn, 'p0');
      expect(g.intent('p0', 'pass'), isNull);
      expect(g.sub, 'flipping');
      expect(g.turn, 'p1');
      // a lower bid is refused
      expect(g.intent('p1', 'bid', {'qty': 1}), isNotNull);
    });

    test('a bid equal to the whole table skips the round of raises', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:f1'});
      g.intent('p1', 'place', {'id': 'p1:f1'});
      g.intent('p2', 'place', {'id': 'p2:f1'});
      expect(g.intent('p0', 'bid', {'qty': 3}), isNull);
      expect(g.sub, 'flipping');
      expect(g.turn, 'p0');
    });

    test('a passed player cannot come back into the same round', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:f1'});
      g.intent('p1', 'place', {'id': 'p1:f1'});
      g.intent('p2', 'place', {'id': 'p2:f1'});
      g.intent('p0', 'bid', {'qty': 1});
      g.intent('p1', 'pass');
      g.intent('p2', 'bid', {'qty': 2}); // raises; p1 stays out
      expect(g.publicView()['passed'], contains('p1'));
      expect(g.turn, 'p0');
      g.intent('p0', 'pass');
      expect(g.sub, 'flipping');
      expect(g.turn, 'p2');
    });
  });

  group('Skull & Roses — flips', () {
    test('the first reveal must be one of your own coasters', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:f1'}); // p0's f1 on the table
      g.intent('p1', 'place', {'id': 'p1:f1'});
      g.intent('p2', 'place', {'id': 'p2:f1'});
      g.intent('p0', 'bid', {'qty': 3});
      // flipping somebody else's coaster first is refused
      expect(g.intent('p0', 'flip', {'id': 'p1:f1'}), 'Devi iniziare da un tuo disco');
    });

    test('only the bidder flips', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:f1'});
      g.intent('p1', 'place', {'id': 'p1:f1'});
      g.intent('p2', 'place', {'id': 'p2:f1'});
      g.intent('p0', 'bid', {'qty': 1});
      g.intent('p1', 'pass');
      g.intent('p2', 'pass');
      expect(g.sub, 'flipping');
      expect(g.intent('p1', 'flip', {'id': 'p1:f1'}), 'Solo chi ha offerto può scoprire');
    });

    test('flipping the declared number of flowers wins the round', () {
      final g = _table(3);
      g.deal();
      // Everyone places a flower. Take the ids from the private view.
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
      expect(g.publicView()['tableCount'], 3);
      expect(g.intent('p0', 'bid', {'qty': 2}), isNull);
      g.intent('p1', 'pass');
      g.intent('p2', 'pass');
      expect(g.sub, 'flipping');
      // p0 flips its own coaster, then p1's: both flowers
      expect(g.intent('p0', 'flip', {'id': 'p0:f1'}), isNull);
      expect(g.publicView()['flipped'], 1);
      expect(g.intent('p0', 'flip', {'id': 'p1:f1'}), isNull);
      expect(g.sub, 'roundOver');
      expect(g.seat('p0')!.score, 1);
      expect(g.publicView()['lastResult']['winner'], 'p0');
      expect(g.phase, PartyPhase.playing);
    });

    test('hitting a skull makes the bidder discard one of their coasters', () {
      final g = _table(3);
      g.deal();
      // p0 places the skull on purpose, p1 and p2 a flower.
      expect(g.intent('p0', 'place', {'id': 'p0:s1'}), isNull);
      _placeSafe(g, 'p1');
      _placeSafe(g, 'p2');
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      g.intent('p1', 'pass');
      g.intent('p2', 'pass');
      expect(g.intent('p0', 'flip', {'id': 'p0:s1'}), isNull);
      expect(g.sub, 'discarding');
      expect(g.publicView()['lastResult']['failed'], true);
      expect(g.publicView()['lastResult']['skull'], 'p0');
      // only the failed bidder may discard
      expect(g.intent('p1', 'discard', {'id': 'p1:f1'}), isNotNull);
      expect(g.intent('p0', 'discard', {'id': 'p0:s1'}), isNull);
      expect(g.privateView('p0')['discs'], hasLength(3));
      expect(g.sub, 'roundOver');
      expect(g.seat('p0')!.score, 0);
    });

    test('a disc in the pile is visible to its owner but not to the others', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'place', {'id': 'p0:s1'});
      final pub = g.publicView();
      final pile = pub['pile'] as List;
      expect((pile.first as Map).containsKey('face'), isFalse);
      final p1View = jsonEncode(g.viewFor('p1'));
      // the only faces in p1's view are p1's own four coasters: nothing about
      // p0's hidden coaster reaches another phone
      expect('"face"'.allMatches(p1View).length, 4);
      expect(jsonEncode(pub).contains('"face"'), isFalse);
      final mine = g.privateView('p0')['discs'] as List;
      expect(mine.firstWhere((d) => d['id'] == 'p0:s1')['face'], 'skull');
    });
  });

  group('Skull & Roses — rounds and victory', () {
    test('next round is only allowed after a finished round', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'next'), 'Il round non è finito');
    });

    test('two rounds won end the match, and the winner starts the next round',
        () {
      final g = _table(3);
      g.deal();
      String? winRound() {
        // p0 places then bids 1, everyone passes, p0 flips its own flower.
        if (g.sub == 'roundOver') expect(g.intent('p0', 'next'), isNull);
        final turn = g.turn!;
        expect(_placeSafe(g, turn), isNull);
        // fill until p0 can bid: place for everyone else
        while (g.sub == 'placing' && g.turn != 'p0') {
          expect(_placeSafe(g, g.turn!), isNull);
        }
        return null;
      }

      // Round 1: make p0 place a flower, bid 1, others pass, flip it.
      winRound();
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      while (g.sub == 'bidding') {
        expect(g.intent(g.turn!, 'pass'), isNull);
      }
      if (g.sub == 'flipping') {
        final mine = (g.privateView('p0')['discs'] as List)
            .where((d) => d['onTable'] == true)
            .toList();
        for (final d in mine) {
          if (g.sub != 'flipping') break;
          g.intent('p0', 'flip', {'id': d['id']});
        }
      }
      if (g.sub == 'discarding') {
        final mine = g.privateView('p0')['discs'] as List;
        g.intent('p0', 'discard', {'id': mine.first['id']});
      }
      expect(g.sub, 'roundOver');
      expect(g.seat('p0')!.score, 1);
      expect(g.intent('p0', 'next'), isNull);
      expect(g.round, 2);
      expect(g.sub, 'placing');
    });
  });
}
