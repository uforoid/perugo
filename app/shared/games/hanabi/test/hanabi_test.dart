import 'dart:convert';
import 'dart:math';

import 'package:game_hanabi/hanabi.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

HanabiGame _table(int n, {int seed = 7}) {
  final g = HanabiGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// The card [who] could legally play right now, if any. The tests are allowed
/// to look at every hand: they drive the match like an accomplice would.
HanabiCard? _playable(HanabiGame g, String who) {
  for (final c in g.handOf(who)) {
    if (c.value == (g.played[c.suit] ?? 0) + 1) return c;
  }
  return null;
}

/// One cheating turn: play a playable card when there is one, otherwise throw
/// away the first card of the hand.
void _step(HanabiGame g) {
  final t = g.turn!;
  final p = _playable(g, t);
  if (p != null) {
    expect(g.intent(t, 'gioca', {'carta': p.id}), isNull);
    return;
  }
  final hand = g.handOf(t);
  if (hand.isEmpty) {
    // Only possible with a hand-built state: clue instead of discarding.
    final other = g.seats.firstWhere((s) => s.id != t).id;
    expect(
        g.intent(t, 'indizio', {
          'bersaglio': other,
          'tipo': 'colore',
          'valore': g.handOf(other).first.suit,
        }),
        isNull);
    return;
  }
  expect(g.intent(t, 'scarta', {'carta': hand.first.id}), isNull);
}

/// Replaces the hand of [who] with a single card, so a test can force a move.
HanabiCard _forceHand(HanabiGame g, String who, String suit, int value,
    {String id = 'forced'}) {
  final card = HanabiCard(id: id, suit: suit, value: value);
  g.hands[who] = [card];
  return card;
}

void main() {
  group('Hanabi — setup', () {
    test('deal gives five cards each in 2-3 players and 8 info tokens', () {
      final g = _table(3)..deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turn');
      expect(g.phaseName, 'turn');
      expect(g.cardsPerPlayer, 5);
      expect(g.turn, 'p0');
      expect(g.deck.length, 50 - 15);
      expect(g.info, HanabiGame.maxInfo);
      expect(g.info, 8);
      expect(g.strikes, 0);
      expect(g.score, 0);
      expect(g.result, isNull);
      for (final s in hanabiSuits) {
        expect(g.played[s], 0);
      }
      for (var i = 0; i < 3; i++) {
        expect(g.handOf('p$i'), hasLength(5));
      }
      expect(g.publicView()['deck'], 35);
      expect(g.publicView()['score'], 0);
      expect(g.publicView()['maxScore'], 25);
      expect(g.publicView()['maxStrikes'], 3);
    });

    test('deal gives four cards each in 4-5 players', () {
      final four = _table(4)..deal();
      expect(four.cardsPerPlayer, 4);
      for (var i = 0; i < 4; i++) {
        expect(four.handOf('p$i'), hasLength(4));
      }
      expect(four.deck.length, 50 - 16);

      final five = _table(5)..deal();
      expect(five.cardsPerPlayer, 4);
      for (var i = 0; i < 5; i++) {
        expect(five.handOf('p$i'), hasLength(4));
      }
      expect(five.deck.length, 50 - 20);
    });

    test('the deck is the 50 card hanabi deck: 5 suits, 1,1,1,2,2,3,3,4,4,5',
        () {
      final g = _table(3)..deal();
      final all = <HanabiCard>[...g.deck];
      for (final s in g.seats) {
        all.addAll(g.handOf(s.id));
      }
      expect(all, hasLength(50));
      expect(all.map((c) => c.id).toSet(), hasLength(50));
      for (final s in hanabiSuits) {
        final ofSuit = all.where((c) => c.suit == s).map((c) => c.value).toList()
          ..sort();
        expect(ofSuit, [1, 1, 1, 2, 2, 3, 3, 4, 4, 5], reason: 'seme $s');
      }
      expect(all.map((c) => c.suit).toSet(), hanabiSuits.toSet());
    });

    test('nobody can act before the match starts', () {
      final g = _table(3);
      expect(g.intent('p0', 'gioca', {'carta': 'c0'}),
          'La partita non è ancora iniziata');
      expect(g.intent('p0', 'scarta', {'carta': 'c0'}),
          'La partita non è ancora iniziata');
    });

    test('only the player in turn may act', () {
      final g = _table(3)..deal();
      final mine = g.handOf('p1').first.id;
      expect(g.intent('p1', 'scarta', {'carta': mine}), 'Non è il tuo turno');
      expect(g.intent('p2', 'gioca', {'carta': g.handOf('p2').first.id}),
          'Non è il tuo turno');
      expect(
          g.intent('p1', 'indizio',
              {'bersaglio': 'p0', 'tipo': 'colore', 'valore': 'rosso'}),
          'Non è il tuo turno');
      expect(g.turn, 'p0');
      expect(g.intent('p0', 'scarta', {'carta': g.handOf('p0').first.id}),
          isNull);
      expect(g.turn, 'p1');
    });

    test('an unknown action is refused', () {
      final g = _table(3)..deal();
      expect(g.intent('p0', 'balla'), 'Azione sconosciuta');
    });

    test('a card that is not in your own hand cannot be played or discarded',
        () {
      final g = _table(3)..deal();
      final others = g.handOf('p1').first.id;
      expect(g.intent('p0', 'gioca', {'carta': others}), 'Carta non in mano');
      expect(g.intent('p0', 'scarta', {'carta': others}), 'Carta non in mano');
      expect(g.intent('p0', 'scarta', {'carta': 'boh'}), 'Carta non in mano');
      expect(g.handOf('p0'), hasLength(5));
      expect(g.strikes, 0);
    });

    test('deal can be re-run for a rematch', () {
      final g = _table(3)..deal();
      _step(g);
      _step(g);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turn');
      expect(g.turn, 'p0');
      expect(g.info, 8);
      expect(g.strikes, 0);
      expect(g.deck.length, 35);
      expect(g.marks, isEmpty);
      expect(g.mistakes, isEmpty);
      expect(g.result, isNull);
      expect(g.score, 0);
    });
  });

  group('Hanabi — giocare', () {
    test('the next number of a suit goes on its pile and you draw a card', () {
      final g = _table(3)..deal();
      final card = _forceHand(g, 'p0', 'rosso', 1);
      expect(g.intent('p0', 'gioca', {'carta': card.id}), isNull);
      expect(g.played['rosso'], 1);
      expect(g.score, 1);
      expect(g.strikes, 0);
      expect(g.handOf('p0'), hasLength(1)); // emptied then refilled from the deck
      expect(g.turn, 'p1');
      expect(g.publicView()['piles'][0]['seme'], 'rosso');
      expect(g.publicView()['piles'][0]['top'], 1);
    });

    test('a card out of order is lost and costs a strike', () {
      final g = _table(3)..deal();
      final card = _forceHand(g, 'p0', 'rosso', 3, id: 'wrong');
      expect(g.intent('p0', 'gioca', {'carta': card.id}), isNull);
      expect(g.played['rosso'], 0);
      expect(g.score, 0);
      expect(g.strikes, 1);
      expect(g.mistakes, hasLength(1));
      expect(g.mistakes.single, {'by': 'p0', 'seme': 'rosso', 'numero': 3});
      expect(g.publicView()['discards'], hasLength(1));
      expect(g.publicView()['discards'][0]['motivo'], 'sbagliata');
      expect(g.turn, 'p1');
      expect(g.phase, PartyPhase.playing);
    });

    test('the third mistake ends the match in defeat', () {
      final g = _table(2)..deal();
      for (var i = 0; i < 3; i++) {
        final who = g.turn!;
        final bad = _forceHand(g, who, 'blu', 4, id: 'bad$i');
        expect(g.intent(who, 'gioca', {'carta': bad.id}), isNull);
      }
      expect(g.strikes, 3);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.phaseName, 'over');
      expect(g.turn, isNull);
      expect(g.result!['defeated'], isTrue);
      expect(g.result!['score'], 0);
      expect(g.result!['perfect'], isFalse);
      expect((g.result!['mistakes'] as List), hasLength(3));
      expect(g.intent(g.seats.first.id, 'scarta', {'carta': 'x'}),
          'La partita è finita');
    });

    test('a full match is driven to the end and scored', () {
      final g = _table(3)..deal();
      var guard = 0;
      while (g.phase == PartyPhase.playing && guard++ < 200) {
        _step(g);
      }
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['score'], g.score);
      expect(res['maxScore'], 25);
      expect(res['perfect'], g.score == 25);
      expect(res['defeated'], isFalse);
      expect(g.score, greaterThan(0));
      expect(res['mistakes'], isA<List>());
    });
  });

  group('Hanabi — scartare', () {
    test('discarding wins back one info token, never above the maximum', () {
      final g = _table(3)..deal();
      g.info = 6;
      final deckBefore = g.deck.length;
      final card = g.handOf('p0').first;
      expect(g.intent('p0', 'scarta', {'carta': card.id}), isNull);
      expect(g.info, 7);
      expect(g.deck.length, deckBefore - 1);
      expect(g.handOf('p0'), hasLength(5));
      expect(g.publicView()['discards'][0]['motivo'], 'scarto');

      g.info = 8;
      expect(g.intent('p1', 'scarta', {'carta': g.handOf('p1').first.id}),
          isNull);
      expect(g.info, HanabiGame.maxInfo);
    });
  });

  group('Hanabi — indizi', () {
    test('a clue costs one token and marks the cards for everybody', () {
      final g = _table(3)..deal();
      final target = g.handOf('p1').first;
      final deckBefore = g.deck.length;
      final handBefore = g.handOf('p0').length;
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'colore',
            'valore': target.suit,
          }),
          isNull);
      expect(g.info, 7);
      expect(g.turn, 'p1');
      // no card is drawn on a clue turn
      expect(g.deck.length, deckBefore);
      expect(g.handOf('p0'), hasLength(handBefore));
      // the marks are public
      final marks = (g.publicView()['marks'] as Map).cast<String, dynamic>();
      final matching = g.handOf('p1').where((c) => c.suit == target.suit);
      for (final c in matching) {
        expect(marks[c.id], {'colore': target.suit});
      }
      expect(marks.keys.toSet(), matching.map((c) => c.id).toSet());
      // and visible in every other phone, including a third player's
      final p2View = g.viewFor('p2');
      expect((p2View['public'] as Map)['marks'], isNotEmpty);
      expect((p2View['public'] as Map)['info'], 7);
    });

    test('a number clue marks by number and stacks on an existing mark', () {
      final g = _table(2)..deal();
      final target = g.handOf('p1').first;
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'colore',
            'valore': target.suit,
          }),
          isNull);
      // p1 answers with a number clue about p0's hand
      final back = g.handOf('p0').first;
      expect(
          g.intent('p1', 'indizio', {
            'bersaglio': 'p0',
            'tipo': 'numero',
            'valore': back.value,
          }),
          isNull);
      final marks = (g.publicView()['marks'] as Map).cast<String, dynamic>();
      for (final c in g.handOf('p1')) {
        if (c.suit == target.suit) {
          expect((marks[c.id] as Map)['colore'], target.suit);
        }
      }
      for (final c in g.handOf('p0')) {
        if (c.value == back.value) {
          expect((marks[c.id] as Map)['numero'], back.value);
        }
      }
      expect(g.info, 6);
    });

    test('an empty clue is refused with an Italian message', () {
      final g = _table(3)..deal();
      g.hands['p1'] = [HanabiCard(id: 'only', suit: 'rosso', value: 2)];
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'colore',
            'valore': 'verde',
          }),
          'Nessuna carta corrisponde a questo indizio');
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'numero',
            'valore': 5,
          }),
          'Nessuna carta corrisponde a questo indizio');
      expect(g.info, 8);
      expect(g.marks, isEmpty);
      expect(g.turn, 'p0');
    });

    test('every illegal clue is refused and costs nothing', () {
      final g = _table(3)..deal();
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p0',
            'tipo': 'colore',
            'valore': 'rosso',
          }),
          'Non puoi dare un indizio a te stesso');
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p9',
            'tipo': 'colore',
            'valore': 'rosso',
          }),
          'Giocatore non trovato');
      expect(
          g.intent('p0', 'indizio',
              {'bersaglio': 'p1', 'tipo': 'sapore', 'valore': 'rosso'}),
          'Tipo di indizio non valido');
      expect(
          g.intent('p0', 'indizio',
              {'bersaglio': 'p1', 'tipo': 'colore', 'valore': 'fucsia'}),
          'Colore non valido');
      expect(
          g.intent('p0', 'indizio',
              {'bersaglio': 'p1', 'tipo': 'numero', 'valore': 9}),
          'Numero non valido');
      expect(
          g.intent('p0', 'indizio',
              {'bersaglio': 'p1', 'tipo': 'numero', 'valore': 'tre'}),
          'Numero non valido');
      g.info = 0;
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'colore',
            'valore': g.handOf('p1').first.suit,
          }),
          'Non hai più segnalini indizio');
      expect(g.info, 0);
      expect(g.marks, isEmpty);
      expect(g.turn, 'p0');
    });
  });

  group('Hanabi — fine del mazzo e punteggio', () {
    test('when the deck runs out everybody gets one last turn', () {
      final g = _table(2)..deal();
      expect(g.deck.length, 40);
      var turns = 0;
      while (g.phase == PartyPhase.playing && turns < 200) {
        final before = g.turn;
        _step(g);
        turns++;
        if (g.phase == PartyPhase.playing) {
          expect(g.turn, isNot(before));
        }
      }
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.turn, isNull);
      expect(g.deck, isEmpty);
      // 40 discards to empty the deck, plus one last turn for the other player
      expect(turns, 41);
      expect(g.endgameTurns, 0);
      expect(g.publicView()['endgameTurns'], 0);
      expect(g.publicView()['deck'], 0);
      final res = g.publicView()['result'] as Map;
      expect(res['score'], g.score);
      expect(res['defeated'], isFalse);
      expect(res['mistakes'], isEmpty);
    });

    test('the score is the sum of the cards laid down in order', () {
      final g = _table(3)..deal();
      expect(g.score, 0);
      g.played['rosso'] = 5;
      g.played['blu'] = 2;
      expect(g.score, 7);
      expect(g.publicView()['score'], 7);
      for (final s in hanabiSuits) {
        g.played[s] = 5;
      }
      expect(g.score, 25);
    });

    test('a perfect 25 reports perfect: true', () {
      final g = _table(3)..deal();
      final order = <HanabiCard>[];
      var n = 0;
      for (var v = 1; v <= 5; v++) {
        for (final s in hanabiSuits) {
          order.add(HanabiCard(id: 'x${n++}', suit: s, value: v));
        }
      }
      // 25 cards in the order they will be laid down: 1 rosso, 1 giallo, …
      // p0/p1/p2 start with the first three, everything else is drawn in time.
      g.hands['p0'] = [order[0]];
      g.hands['p1'] = [order[1]];
      g.hands['p2'] = [order[2]];
      final junk = HanabiCard(id: 'jx', suit: 'rosso', value: 1);
      g.deck
        ..clear()
        ..add(junk)
        ..addAll(order.sublist(3).reversed);
      expect(g.deck, hasLength(23));

      var turns = 0;
      while (g.phase == PartyPhase.playing && turns < 60) {
        final t = g.turn!;
        final card = _playable(g, t);
        expect(card, isNotNull, reason: 'turno $turns: $t non ha carte buone');
        expect(g.intent(t, 'gioca', {'carta': card!.id}), isNull);
        turns++;
      }
      expect(turns, 25);
      expect(g.strikes, 0);
      expect(g.score, 25);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['score'], 25);
      expect(res['maxScore'], 25);
      expect(res['perfect'], isTrue);
      expect(res['defeated'], isFalse);
      expect(res['mistakes'], isEmpty);
    });
  });

  group('Hanabi — abbandoni', () {
    test('se sparisce chi è di turno la partita arriva comunque alla fine', () {
      for (final seed in [7, 11, 23, 42]) {
        final g = _table(3, seed: seed)..deal();
        expect(g.turn, 'p0');
        g.eliminate('p0');
        expect(g.seat('p0')!.out, isTrue);
        expect(g.turn, 'p1', reason: 'seed $seed');
        var guard = 0;
        while (g.phase == PartyPhase.playing && guard++ < 200) {
          final t = g.turn;
          expect(t, isNotNull, reason: 'seed $seed: nessuno di turno');
          expect(g.seat(t!)!.out, isFalse,
              reason: 'seed $seed: di turno c\'è chi è uscito');
          _step(g);
        }
        expect(g.phase, PartyPhase.over, reason: 'seed $seed');
        expect(g.sub, 'over');
      }
    });

    test('se spariscono tutti la partita si chiude subito', () {
      final g = _table(2)..deal();
      g.eliminate('p0');
      expect(g.turn, 'p1');
      g.eliminate('p1');
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.turn, isNull);
      expect(g.result!['defeated'], isTrue);
    });

    test('un giocatore uscito o sconosciuto non può agire', () {
      final g = _table(3)..deal();
      final carta = g.handOf('p0').first.id;
      expect(g.intent('p9', 'scarta', {'carta': carta}),
          'Giocatore sconosciuto');
      g.eliminate('p1');
      expect(g.intent('p1', 'scarta', {'carta': g.handOf('p1').first.id}),
          'Non stai più giocando');
      // e nessuno può dare un indizio alla mano di chi se n'è andato
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'colore',
            'valore': g.handOf('p1').first.suit,
          }),
          'Quel giocatore non sta più giocando');
      expect(g.info, HanabiGame.maxInfo);
      expect(g.turn, 'p0');
    });

    test('un numero di indizio frazionario non viene troncato in silenzio', () {
      final g = _table(3)..deal();
      g.hands['p1'] = [HanabiCard(id: 'x1', suit: 'rosso', value: 2)];
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'numero',
            'valore': 2.7,
          }),
          'Numero non valido');
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'numero',
            'valore': 2.0,
          }),
          'Numero non valido');
      expect(g.marks, isEmpty);
      expect(g.info, HanabiGame.maxInfo);
      expect(g.turn, 'p0');
      // il numero intero, o la sua forma testuale, funziona ancora
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'numero',
            'valore': '2',
          }),
          isNull);
      expect(g.info, HanabiGame.maxInfo - 1);
      expect(g.handOf('p1'), isNotEmpty);
    });
  });

  group('Hanabi — segretezza', () {
    test('a player sees the others hands and none of their own cards', () {
      final g = _table(3)..deal();
      for (final s in g.seats) {
        final me = s.id;
        final view = g.viewFor(me);
        final priv = (view['me'] as Map).cast<String, dynamic>();
        final hands = (priv['hands'] as Map).cast<String, dynamic>();
        expect(hands.keys.toSet(),
            g.seats.map((x) => x.id).toSet()..remove(me));
        expect((priv['mine'] as List), hasLength(5));
        for (final other in g.seats) {
          if (other.id == me) continue;
          final shown = (hands[other.id] as List).cast<Map>();
          final real = g.handOf(other.id);
          expect(shown, hasLength(real.length));
          for (var i = 0; i < real.length; i++) {
            expect(shown[i]['suit'], real[i].suit);
            expect(shown[i]['value'], real[i].value);
          }
        }
        // my own cards are there as bare ids, never with a face
        final raw = jsonEncode(view);
        expect('"value"'.allMatches(raw).length, 10);
        for (final c in g.handOf(me)) {
          expect(raw.contains('"id":"${c.id}","suit"'), isFalse);
        }
      }
    });

    test('the public view never carries a card face', () {
      final g = _table(4)..deal();
      // a clue is public information, so marks are in the public view: they
      // say "these cards are red", which is exactly what a clue means.
      final target = g.handOf('p1').first;
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'colore',
            'valore': target.suit,
          }),
          isNull);
      final pub = jsonEncode(g.publicView());
      expect(pub.contains('"value"'), isFalse);
      expect(pub.contains('"suit"'), isFalse);
      expect(pub.contains('"hands"'), isFalse);
      // marks carry clue information only, never a whole hand
      final marks = (g.publicView()['marks'] as Map).cast<String, dynamic>();
      final marked = g.handOf('p1').where((c) => c.suit == target.suit);
      expect(marks.keys.toSet(), marked.map((c) => c.id).toSet());
      for (final m in marks.values) {
        expect((m as Map).containsKey('numero'), isFalse);
        expect(m['colore'], target.suit);
      }
      // hand sizes are public, faces are not
      final sizes = (g.publicView()['handSizes'] as Map).cast<String, int>();
      expect(sizes['p1'], 4);
      expect(sizes.keys, containsAll(['p0', 'p1', 'p2', 'p3']));
    });

    test('a clue mark does not tell the owner what the card is worth', () {
      final g = _table(2)..deal();
      final card = g.handOf('p1').first;
      expect(
          g.intent('p0', 'indizio', {
            'bersaglio': 'p1',
            'tipo': 'colore',
            'valore': card.suit,
          }),
          isNull);
      final raw = jsonEncode(g.viewFor('p1'));
      // p1 knows the colour (public clue), not the number
      expect(raw.contains('"colore":"${card.suit}"'), isTrue);
      expect(g.privateView('p1')['hands'], isNot(contains('p1')));
      final mineIds = (g.privateView('p1')['mine'] as List)
          .map((e) => '${(e as Map)['id']}')
          .toList();
      expect(mineIds, contains(card.id));
      // and the only faces in p1's view are p0's cards
      expect('"value"'.allMatches(raw).length, g.handOf('p0').length);
    });
  });
}
