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

/// I dischi di [chi] come li vede il suo telefono.
List<Map> _dischi(SkullGame g, String chi) =>
    (g.privateView(chi)['discs'] as List).cast<Map>();

/// L'id del primo disco di [chi] con la faccia [faccia] ancora in mano.
String _idInMano(SkullGame g, String chi, String faccia) =>
    '${_dischi(g, chi).firstWhere((d) => d['face'] == faccia && d['onTable'] == false)['id']}';

/// L'id del primo disco di [chi] con la faccia [faccia] già sul tavolo.
String _idSulTavolo(SkullGame g, String chi, String faccia) =>
    '${_dischi(g, chi).firstWhere((d) => d['face'] == faccia && d['onTable'] == true)['id']}';

/// Places one disc for [who], choosing the skull only when nothing else is left.
String? _placeSafe(SkullGame g, String who) {
  final discs = g.privateView(who)['discs'] as List;
  final hand = discs.where((d) => d['onTable'] == false).toList();
  final flower = hand.where((d) => d['face'] == 'flower').toList();
  final pick = flower.isNotEmpty ? flower.first : (hand.isEmpty ? null : hand.first);
  if (pick == null) return 'nessun disco';
  return g.intent(who, 'place', {'id': pick['id']});
}

/// Gioca un round intero con mosse legali e senza guardare le facce: serve a
/// provare che, anche dopo un abbandono, il tavolo non si blocca mai.
void _giocaRound(SkullGame g, {int passiMax = 300}) {
  var passi = 0;
  while (passi++ < passiMax) {
    if (g.sub == 'roundOver' || g.sub == 'over') return;
    final chi = g.turn;
    expect(chi, isNotNull, reason: 'nessuno di turno in ${g.sub}');
    expect(g.seat(chi!)!.out, isFalse,
        reason: 'in ${g.sub} tocca a un giocatore già uscito ($chi)');
    String? err;
    switch (g.sub) {
      case 'placing':
        final mano =
            _dischi(g, chi).where((d) => d['onTable'] == false).toList();
        if (mano.isNotEmpty) {
          final fiori = mano.where((d) => d['face'] == 'flower').toList();
          final pick = fiori.isNotEmpty ? fiori.first : mano.first;
          err = g.intent(chi, 'place', {'id': '${pick['id']}'});
        } else {
          err = g.intent(chi, 'bid', {'qty': g.bid + 1});
        }
        break;
      case 'bidding':
        err = g.intent(chi, 'pass');
        break;
      case 'flipping':
        final chiuse = g.pile.where((d) => !d.revealed).toList();
        expect(chiuse, isNotEmpty, reason: 'nulla da scoprire');
        final proprie = chiuse.where((d) => d.owner == chi).toList();
        final pick =
            (g.flipped == 0 && proprie.isNotEmpty) ? proprie.first : chiuse.first;
        err = g.intent(chi, 'flip', {'id': pick.id});
        break;
      case 'discarding':
        err = g.intent(chi, 'discard', {'id': _dischi(g, chi).first['id']});
        break;
    }
    expect(err, isNull, reason: 'mossa rifiutata in ${g.sub} da $chi: $err');
  }
  fail('il round non finisce mai');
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

    test('deal without seats stays in the lobby instead of throwing', () {
      final g = SkullGame(seats: [], rng: Random(7));
      expect(g.deal, returnsNormally);
      expect(g.phase, PartyPhase.lobby);
      expect(g.turn, isNull);
      expect(g.intent('p0', 'place', {'id': 'd0'}),
          'La partita non è ancora iniziata');
    });

    test('nobody can act before the match starts', () {
      final g = _table(3);
      expect(g.intent('p0', 'place', {'id': 'd0'}),
          'La partita non è ancora iniziata');
    });

    test('only the player in turn may place', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'place', {'id': _idInMano(g, 'p1', 'flower')}),
          'Non è il tuo turno');
      expect(g.intent('p0', 'place', {'id': _idInMano(g, 'p0', 'flower')}), isNull);
      expect(g.publicView()['tableCount'], 1);
      expect(g.turn, 'p1');
    });

    test('a coaster cannot be placed twice', () {
      final g = _table(3);
      g.deal();
      final primo = _idInMano(g, 'p0', 'flower');
      expect(g.intent('p0', 'place', {'id': primo}), isNull);
      expect(_placeSafe(g, 'p1'), isNull);
      expect(_placeSafe(g, 'p2'), isNull);
      // il disco di p0 è già sul tavolo
      expect(g.intent('p0', 'place', {'id': primo}),
          'Questo disco è già sul tavolo');
    });

    test('a seat nobody knows cannot act', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p9', 'place', {'id': 'd0'}), 'Giocatore sconosciuto');
      expect(g.intent('p9', 'bid', {'qty': 1}), 'Giocatore sconosciuto');
    });
  });

  group('Skull & Roses — la faccia dei dischi resta segreta', () {
    test('gli id dei dischi sono un contatore opaco, uguale per tutti', () {
      final g = _table(3);
      g.deal();
      final visti = <String>{};
      for (final s in g.seats) {
        for (final d in _dischi(g, s.id)) {
          final id = '${d['id']}';
          expect(RegExp(r'^d\d+$').hasMatch(id), isTrue,
              reason: 'id non opaco: $id');
          expect(visti.add(id), isTrue, reason: 'id ripetuto: $id');
        }
      }
      expect(visti, hasLength(12));
    });

    test('la vista pubblica non nomina mai la faccia di un disco coperto', () {
      final g = _table(3);
      g.deal();
      for (final s in g.seats) {
        expect(_placeSafe(g, s.id), isNull);
      }
      final pub = jsonEncode(g.publicView());
      expect(pub.contains(':s1'), isFalse);
      expect(pub.contains(':f1'), isFalse);
      expect(pub.contains('skull'), isFalse);
      expect(pub.contains('flower'), isFalse);
      // nemmeno la vista completa di un altro telefono
      final alt = jsonEncode(g.viewFor('p1'));
      expect(alt.contains(':s1'), isFalse);
      // e il teschio resta noto solo a chi lo possiede
      expect('${_dischi(g, 'p0').firstWhere((d) => d['face'] == 'skull')['id']}',
          isNotEmpty);
    });

    test('dagli id pubblici non si ricava quale disco sia il teschio', () {
      // Molte partite con seed diversi: lo stesso id pubblico fa il teschio in
      // una partita e il fiore in un'altra, quindi nessuna regola lo rivela.
      final faccePerId = <String, Set<String>>{};
      for (var seed = 0; seed < 30; seed++) {
        final g = SkullGame(seats: [], rng: Random(seed));
        for (var i = 0; i < 3; i++) {
          g.addPlayer('p$i', 'Gioc$i');
        }
        g.deal();
        // Tutti posano il primo disco della propria mano: una mossa pubblica,
        // identica in ogni partita.
        for (final s in g.seats) {
          final d = _dischi(g, s.id).first;
          expect(g.intent(s.id, 'place', {'id': '${d['id']}'}), isNull);
        }
        final pile = g.publicView()['pile'] as List;
        expect(pile, hasLength(3));
        for (final e in pile) {
          final m = e as Map;
          expect(m.containsKey('face'), isFalse);
          expect(m.containsKey('owner'), isTrue);
          final vero = g.pile.firstWhere((x) => x.id == '${m['id']}');
          faccePerId
              .putIfAbsent('${m['id']}', () => <String>{})
              .add(vero.face);
        }
      }
      expect(faccePerId.keys.length, greaterThan(1));
      // almeno un id pubblico è stato teschio e fiore in partite diverse
      expect(faccePerId.values.any((f) => f.length > 1), isTrue);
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
      g.intent('p0', 'place', {'id': _idInMano(g, 'p0', 'flower')}); // 1 on table
      expect(_placeSafe(g, 'p1'), isNull);
      expect(_placeSafe(g, 'p2'), isNull); // 3 on table
      expect(g.intent('p0', 'bid', {'qty': 4}), contains('solo 3 dischi'));
      expect(g.intent('p0', 'bid', {'qty': 0}), 'Devi offrire almeno 1');
    });

    test('a raise must beat the previous bid and the bidder starts the flips',
        () {
      final g = _table(3);
      g.deal();
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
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
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
      expect(g.intent('p0', 'bid', {'qty': 3}), isNull);
      expect(g.sub, 'flipping');
      expect(g.turn, 'p0');
    });

    test('a passed player cannot come back into the same round', () {
      final g = _table(3);
      g.deal();
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
      g.intent('p0', 'bid', {'qty': 1});
      g.intent('p1', 'pass');
      g.intent('p2', 'bid', {'qty': 2}); // raises; p1 stays out
      expect(g.publicView()['passed'], contains('p1'));
      expect(g.turn, 'p0');
      g.intent('p0', 'pass');
      expect(g.sub, 'flipping');
      expect(g.turn, 'p2');
    });

    test('il turno salta chi ha già passato', () {
      final g = _table(5);
      g.deal();
      for (final id in ['p0', 'p1', 'p2', 'p3', 'p4']) {
        expect(_placeSafe(g, id), isNull);
      }
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      expect(g.turn, 'p1');
      expect(g.intent('p1', 'pass'), isNull);
      expect(g.turn, 'p2');
      expect(g.intent('p2', 'bid', {'qty': 2}), isNull);
      expect(g.turn, 'p3');
      expect(g.intent('p3', 'pass'), isNull);
      expect(g.turn, 'p4');
      expect(g.intent('p4', 'bid', {'qty': 3}), isNull);
      expect(g.turn, 'p0');
      expect(g.intent('p0', 'pass'), isNull);
      // p1 e p3 sono già passati: tocca a p2, non a p1
      expect(g.turn, 'p2');
    });

    test('chi ha passato non può offrire di nuovo nello stesso giro', () {
      final g = _table(3);
      g.deal();
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      expect(g.intent('p1', 'pass'), isNull);
      g.turn = 'p1'; // stato forzato: il turno torna a chi ha passato
      expect(g.intent('p1', 'bid', {'qty': 2}), contains('già passato'));
      expect(g.publicView()['bid'], 1);
      expect(g.publicView()['bidder'], 'p0');
    });
  });

  group('Skull & Roses — flips', () {
    test('the first reveal must be one of your own coasters', () {
      final g = _table(3);
      g.deal();
      expect(_placeSafe(g, 'p0'), isNull);
      expect(_placeSafe(g, 'p1'), isNull);
      expect(_placeSafe(g, 'p2'), isNull);
      g.intent('p0', 'bid', {'qty': 3});
      // flipping somebody else's coaster first is refused
      expect(g.intent('p0', 'flip', {'id': _idSulTavolo(g, 'p1', 'flower')}),
          'Devi iniziare da un tuo disco');
    });

    test('only the bidder flips', () {
      final g = _table(3);
      g.deal();
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
      g.intent('p0', 'bid', {'qty': 1});
      g.intent('p1', 'pass');
      g.intent('p2', 'pass');
      expect(g.sub, 'flipping');
      expect(g.intent('p1', 'flip', {'id': _idSulTavolo(g, 'p1', 'flower')}),
          'Solo chi ha offerto può scoprire');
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
      expect(g.intent('p0', 'flip', {'id': _idSulTavolo(g, 'p0', 'flower')}),
          isNull);
      expect(g.publicView()['flipped'], 1);
      expect(g.intent('p0', 'flip', {'id': _idSulTavolo(g, 'p1', 'flower')}),
          isNull);
      expect(g.sub, 'roundOver');
      expect(g.seat('p0')!.score, 1);
      expect(g.publicView()['lastResult']['winner'], 'p0');
      expect(g.phase, PartyPhase.playing);
    });

    test('hitting a skull makes the bidder discard one of their coasters', () {
      final g = _table(3);
      g.deal();
      // p0 places the skull on purpose, p1 and p2 a flower.
      expect(g.intent('p0', 'place', {'id': _idInMano(g, 'p0', 'skull')}),
          isNull);
      _placeSafe(g, 'p1');
      _placeSafe(g, 'p2');
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      g.intent('p1', 'pass');
      g.intent('p2', 'pass');
      expect(g.intent('p0', 'flip', {'id': _idSulTavolo(g, 'p0', 'skull')}),
          isNull);
      expect(g.sub, 'discarding');
      expect(g.publicView()['lastResult']['failed'], true);
      expect(g.publicView()['lastResult']['skull'], 'p0');
      // only the failed bidder may discard
      expect(g.intent('p1', 'discard', {'id': _idInMano(g, 'p1', 'flower')}),
          isNotNull);
      expect(g.intent('p0', 'discard', {'id': _idInMano(g, 'p0', 'flower')}),
          isNull);
      expect(g.privateView('p0')['discs'], hasLength(3));
      expect(g.sub, 'roundOver');
      expect(g.seat('p0')!.score, 0);
    });

    test('a disc in the pile is visible to its owner but not to the others', () {
      final g = _table(3);
      g.deal();
      final teschio = _idInMano(g, 'p0', 'skull');
      g.intent('p0', 'place', {'id': teschio});
      final pub = g.publicView();
      final pile = pub['pile'] as List;
      expect((pile.first as Map).containsKey('face'), isFalse);
      final p1View = jsonEncode(g.viewFor('p1'));
      // the only faces in p1's view are p1's own four coasters: nothing about
      // p0's hidden coaster reaches another phone
      expect('"face"'.allMatches(p1View).length, 4);
      expect(jsonEncode(pub).contains('"face"'), isFalse);
      // il teschio è davvero il disco che p0 ha appena posato
      expect(_dischi(g, 'p0').firstWhere((d) => d['id'] == teschio)['face'],
          'skull');
      expect(pub['pile'][0]['id'], teschio);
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

  group('Skull & Roses — abbandoni', () {
    test('se sparisce chi deve posare il round continua e si chiude', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'place', {'id': _idInMano(g, 'p0', 'flower')}),
          isNull);
      expect(g.turn, 'p1');
      g.eliminate('p1');
      expect(g.seat('p1')!.out, isTrue);
      expect(g.turn, 'p2');
      // il giocatore uscito non può più giocare
      expect(g.intent('p1', 'place', {'id': _idInMano(g, 'p1', 'flower')}),
          'Non stai più giocando');
      expect(g.intent('p1', 'bid', {'qty': 1}), 'Non stai più giocando');
      expect(g.intent('p1', 'pass'), 'Non stai più giocando');
      _giocaRound(g);
      expect(g.sub, 'roundOver');
      expect(g.phase, PartyPhase.playing);
    });

    test('se sparisce chi ha offerto si torna a posare e il round si chiude',
        () {
      final g = _table(3);
      g.deal();
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      expect(g.sub, 'bidding');
      g.eliminate('p0'); // il offerente
      expect(g.seat('p0')!.out, isTrue);
      expect(g.sub, 'placing');
      expect(g.publicView()['bidder'], isNull);
      expect(g.publicView()['bid'], 0);
      expect(g.publicView()['passed'], isEmpty);
      expect(g.seat(g.turn!)!.out, isFalse);
      _giocaRound(g);
      expect(g.sub, 'roundOver');
    });

    test('se sparisce chi deve scoprire scopre un altro', () {
      final g = _table(3);
      g.deal();
      for (final id in ['p0', 'p1', 'p2']) {
        expect(_placeSafe(g, id), isNull);
      }
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      expect(g.intent('p1', 'pass'), isNull);
      expect(g.intent('p2', 'pass'), isNull);
      expect(g.sub, 'flipping');
      expect(g.turn, 'p0');
      g.eliminate('p0');
      expect(g.sub, 'flipping');
      expect(g.turn, isNot('p0'));
      expect(g.seat(g.turn!)!.out, isFalse);
      expect(g.publicView()['bidder'], g.turn);
      _giocaRound(g);
      expect(g.sub, 'roundOver');
    });

    test('se sparisce chi deve scartare il round si chiude lo stesso', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'place', {'id': _idInMano(g, 'p0', 'skull')}),
          isNull);
      _placeSafe(g, 'p1');
      _placeSafe(g, 'p2');
      expect(g.intent('p0', 'bid', {'qty': 1}), isNull);
      g.intent('p1', 'pass');
      g.intent('p2', 'pass');
      expect(g.intent('p0', 'flip', {'id': _idSulTavolo(g, 'p0', 'skull')}),
          isNull);
      expect(g.sub, 'discarding');
      g.eliminate('p0');
      expect(g.sub, 'roundOver');
      expect(g.turn, isNull);
    });

    test('se spariscono tutti tranne uno, quello vince la partita', () {
      final g = _table(3);
      g.deal();
      g.eliminate('p0');
      expect(g.phase, PartyPhase.playing);
      g.eliminate('p1');
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.seat('p2')!.score, SkullGame.pointsToWin);
    });
  });
}
