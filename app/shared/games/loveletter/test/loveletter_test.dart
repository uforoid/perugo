import 'dart:convert';
import 'dart:math';

import 'package:game_loveletter/loveletter.dart';
import 'package:game_loveletter/rules.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

LoveLetterGame _table(int n, {int seed = 7}) {
  final g = LoveLetterGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Forces the hands (test-only scenario setup: the state is a plain machine).
void _hands(LoveLetterGame g, Map<String, List<String>> h) {
  for (final e in h.entries) {
    g.hands[e.key] = List<String>.of(e.value);
  }
}

/// The cards a player is holding, as seen from their own phone.
List<String> _mano(LoveLetterGame g, String id) =>
    ((g.viewFor(id)['me'] as Map)['mano'] as List)
        .map((e) => '${(e as Map)['carta']}')
        .toList();

/// No hidden card of any player may appear in the public view, and every
/// player's view must carry exactly their own cards. Cards on the table
/// (discard pile) and the cards announced aloud are public by the rules, so
/// they are skipped.
void _expectNoLeak(LoveLetterGame g) {
  final pub = jsonEncode(g.publicView());
  final pubblici = _cartePubbliche(g);
  for (final s in g.seats) {
    for (final c in g.hands[s.id] ?? const <String>[]) {
      if (pubblici.contains(c)) continue;
      expect(pub.contains('"$c"'), isFalse,
          reason: 'la carta nascosta $c di ${s.id} compare nel publicView');
    }
    // ogni giocatore vede solo la propria mano, gli scarti e ciò che ha
    // sbirciato: il numero di carte nella sua vista è esattamente quello.
    expect(_mano(g, s.id), g.hands[s.id] ?? const <String>[],
        reason: 'la mano di ${s.id} non corrisponde a quella del server');
    _expectCardCount(g, s.id);
  }
}

/// The `"carta"` keys inside a player's full view must be exactly: own hand,
/// own peek, legal moves, public discard and the announced play.
void _expectCardCount(LoveLetterGame g, String id) {
  final view = g.viewFor(id);
  final me = (view['me'] as Map).cast<String, dynamic>();
  final atteso = ((me['mano'] as List?)?.length ?? 0) +
      (me['sbirciata'] == null ? 0 : 1) +
      ((me['giocate'] as List?)?.length ?? 0) +
      g.discard.length +
      (g.action == null ? 0 : 1);
  expect('"carta"'.allMatches(jsonEncode(view)).length, atteso,
      reason: 'vista di $id: carte non previste');
}

/// Card names the table may legitimately know: the discard pile and the
/// cards announced aloud (the played card and the name guessed by a Guardia).
Set<String> _cartePubbliche(LoveLetterGame g) => <String>{
      ...g.discard.map((d) => '${d['carta']}'),
      if (g.action?['carta'] != null) '${g.action!['carta']}',
      if (g.action?['nome'] != null) '${g.action!['nome']}',
    };

/// Plays the round to its end with the first legal move of whoever is in turn.
void _giocaRound(LoveLetterGame g) {
  var passi = 0;
  while (g.sub == 'turn' && passi++ < 400) {
    final chi = g.turn!;
    final mosse = g.legalMoves(chi);
    expect(mosse, isNotEmpty, reason: '$chi non ha giocate legali');
    final err = g.intent(chi, 'gioca', mosse.first);
    expect(err, isNull, reason: 'giocata rifiutata ($err): ${mosse.first}');
    _expectNoLeak(g);
  }
  expect(g.sub, isNot('turn'), reason: 'il round non finisce mai');
}

/// Porta la partita fino in fondo giocando a caso fra le mosse legali: serve a
/// provare che il tavolo non si blocca mai, nemmeno dopo un abbandono.
void _giocaFinoAllaFine(LoveLetterGame g, {int passiMax = 800}) {
  var passi = 0;
  while (g.phase != PartyPhase.over && passi++ < passiMax) {
    if (g.sub == 'roundOver') {
      final vivo =
          g.seats.firstWhere((s) => !s.out, orElse: () => g.seats.first);
      expect(g.intent(vivo.id, 'next'), isNull);
      continue;
    }
    final chi = g.turn;
    expect(chi, isNotNull, reason: 'nessuno di turno in ${g.sub}');
    expect(g.seat(chi!)!.out, isFalse,
        reason: 'in ${g.sub} tocca a un giocatore già uscito ($chi)');
    final mosse = g.legalMoves(chi);
    expect(mosse, isNotEmpty, reason: '$chi non ha giocate legali');
    final m = mosse[passi % mosse.length];
    expect(g.intent(chi, 'gioca', m), isNull, reason: 'giocata rifiutata: $m');
  }
  expect(g.phase, PartyPhase.over, reason: 'la partita non finisce mai');
}

void main() {
  group('Love Letter — preparazione', () {
    test('deal() distribuisce 16 carte: scarti coperti, mani, mazzo', () {
      final g = _table(2);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turn');
      expect(g.phaseName, 'turn');
      expect(g.round, 1);
      expect(g.turn, 'p0');
      expect(g.target, 7);
      expect(g.removed.length, 3);
      // il primo di turno ha già pescato: ha 2 carte, l'altro 1.
      expect(g.hands['p0'], hasLength(2));
      expect(g.hands['p1'], hasLength(1));
      expect(g.deck, hasLength(10));
      expect(g.removed.length + 2 + 1 + g.deck.length, 16);
      expect(g.discard, isEmpty);
      for (final s in g.seats) {
        expect(s.score, 0);
        expect(s.out, isFalse);
      }
    });

    test('3 giocatori: una carta coperta e si vince a 5 favori', () {
      final g = _table(3);
      g.deal();
      expect(g.removed, hasLength(1));
      expect(g.target, 5);
      expect(g.hands['p0'], hasLength(2));
      expect(g.hands['p1'], hasLength(1));
      expect(g.hands['p2'], hasLength(1));
      expect(g.deck, hasLength(11));
      expect(g.removed.length + 2 + 1 + 1 + g.deck.length, 16);
    });

    test('4 giocatori: nessuna carta coperta e si vince a 4 favori', () {
      final g = _table(4);
      g.deal();
      expect(g.removed, isEmpty);
      expect(g.target, 4);
      expect(g.hands['p0'], hasLength(2));
      expect(g.deck, hasLength(11));
    });

    test('nessuno può agire prima che la partita inizi', () {
      final g = _table(3);
      expect(g.intent('p0', 'gioca', {'carta': 'guardia'}),
          'La partita non è ancora iniziata');
      expect(g.intent('p0', 'next'), 'La partita non è ancora iniziata');
    });

    test('deal() è ripetibile: la rivincita azzera tutto', () {
      final g = _table(2);
      g.deal();
      _giocaRound(g);
      expect(g.sub, 'roundOver');
      g.deal();
      expect(g.round, 1);
      expect(g.sub, 'turn');
      expect(g.phase, PartyPhase.playing);
      expect(g.lastResult, isNull);
      expect(g.discard, isEmpty);
      expect(g.protectedSeats, isEmpty);
      for (final s in g.seats) {
        expect(s.score, 0);
        expect(s.out, isFalse);
      }
    });
  });

  group('Love Letter — giocate rifiutate', () {
    test('azione sconosciuta', () {
      final g = _table(2);
      g.deal();
      expect(g.intent('p0', 'vola'), 'Azione sconosciuta');
    });

    test('non è il tuo turno', () {
      final g = _table(2);
      g.deal();
      expect(g.intent('p1', 'gioca', {'carta': g.hands['p1']!.first}),
          'Non è il tuo turno');
    });

    test('non puoi giocare una carta che non hai', () {
      final g = _table(2);
      g.deal();
      _hands(g, {'p0': ['guardia', 'ancella']});
      expect(g.intent('p0', 'gioca', {'carta': 'principessa'}),
          'Non hai questa carta in mano');
    });

    test('carta inesistente', () {
      final g = _table(2);
      g.deal();
      _hands(g, {'p0': ['guardia', 'ancella']});
      expect(g.intent('p0', 'gioca', {'carta': 'drago'}), 'Carta non valida');
      expect(g.intent('p0', 'gioca', {}), 'Carta non valida');
    });

    test('next prima della fine del round', () {
      final g = _table(2);
      g.deal();
      expect(g.intent('p0', 'next'), 'Il round non è finito');
    });

    test('la Guardia pretende un bersaglio e una carta da nominare', () {
      final g = _table(2);
      g.deal();
      _hands(g, {'p0': ['guardia', 'ancella']});
      expect(g.intent('p0', 'gioca', {'carta': 'guardia'}),
          'Scegli un bersaglio');
      expect(g.intent('p0', 'gioca', {'carta': 'guardia', 'bersaglio': 'p1'}),
          'Devi nominare una carta valida');
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 'guardia'}),
          'Non puoi nominare la Guardia');
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 'drago'}),
          'Devi nominare una carta valida');
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p0', 'nome': 're'}),
          'Non puoi scegliere te stesso');
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p9', 'nome': 're'}),
          'Bersaglio non valido');
    });

    test('un bersaglio già fuori dal round non si può scegliere', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['guardia', 'ancella'],
        'p1': ['re'],
        'p2': ['ancella'],
      });
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 're'}),
          isNull);
      expect(g.seat('p1')!.out, isTrue);
      expect(g.turn, 'p2');
      _hands(g, {'p2': ['barone', 'ancella']});
      expect(
          g.intent('p2', 'gioca', {'carta': 'barone', 'bersaglio': 'p1'}),
          'Quel giocatore è già fuori dal round');
    });

    test('non si può bersagliare chi è protetto dall\'Ancella', () {
      final g = _table(2);
      g.deal();
      _hands(g, {'p0': ['ancella', 'guardia']});
      expect(g.intent('p0', 'gioca', {'carta': 'ancella'}), isNull);
      expect(g.protectedSeats, contains('p0'));
      _hands(g, {'p1': ['sacerdote', 're']});
      expect(
          g.intent('p1', 'gioca', {'carta': 'sacerdote', 'bersaglio': 'p0'}),
          contains('Ancella'));
      expect(
          g.intent('p1', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p0', 'nome': 're'}),
          'Non hai questa carta in mano');
    });
  });

  group('Love Letter — gli effetti delle carte', () {
    test('la Guardia che indovina elimina il bersaglio', () {
      final g = _table(2);
      g.deal();
      _hands(g, {
        'p0': ['guardia', 'ancella'],
        'p1': ['re'],
      });
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 're'}),
          isNull);
      expect(g.seat('p1')!.out, isTrue);
      expect(g.hands['p1'], isEmpty);
      // resta solo p0: il round è suo
      expect(g.sub, 'roundOver');
      expect(g.lastResult!['winner'], 'p0');
      expect(g.lastResult!['motivo'], 'unico');
      expect(g.seat('p0')!.score, 1);
      // la carta del giocatore uscito è pubblica
      expect(g.discard.map((d) => d['carta']), contains('re'));
    });

    test('la Guardia che sbaglia non fa nulla', () {
      final g = _table(2);
      g.deal();
      _hands(g, {
        'p0': ['guardia', 'ancella'],
        'p1': ['re'],
      });
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 'principessa'}),
          isNull);
      expect(g.seat('p1')!.out, isFalse);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
      expect(_mano(g, 'p1'), contains('re'));
    });

    test('il Sacerdote fa sbirciare una carta solo a chi lo gioca', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['sacerdote', 'guardia'],
        'p1': ['principessa'],
        'p2': ['ancella'],
      });
      expect(
          g.intent('p0', 'gioca', {'carta': 'sacerdote', 'bersaglio': 'p1'}),
          isNull);
      final sbirciata = (g.privateView('p0')['sbirciata'] as Map);
      expect(sbirciata['carta'], 'principessa');
      expect(sbirciata['bersaglio'], 'p1');
      expect(sbirciata['nome'], 'Gioc1');
      // gli altri non vedono nulla
      expect(g.privateView('p2')['sbirciata'], isNull);
      expect(g.privateView('p1')['sbirciata'], isNull);
      expect(jsonEncode(g.publicView()).contains('"principessa"'), isFalse);
      _expectNoLeak(g);
    });

    test('il Barone elimina chi ha la carta più bassa', () {
      final g = _table(2);
      g.deal();
      _hands(g, {
        'p0': ['barone', 're'],
        'p1': ['guardia'],
      });
      expect(g.intent('p0', 'gioca', {'carta': 'barone', 'bersaglio': 'p1'}),
          isNull);
      expect(g.seat('p1')!.out, isTrue);
      expect(g.sub, 'roundOver');
      expect(g.lastResult!['winner'], 'p0');
      final confronto =
          g.discard.where((d) => d['motivo'] == 'barone').map((d) => d['carta']);
      expect(confronto, containsAll(<String>['re', 'guardia']));
    });

    test('il Barone con carte pari non elimina nessuno', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['barone', 'ancella'],
        'p1': ['ancella'],
        'p2': ['re'],
      });
      expect(g.intent('p0', 'gioca', {'carta': 'barone', 'bersaglio': 'p1'}),
          isNull);
      expect(g.seat('p0')!.out, isFalse);
      expect(g.seat('p1')!.out, isFalse);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
      expect(g.action!['esito'], contains(contains('Parità')));
    });

    test('il Barone può far uscire chi lo ha giocato', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['barone', 'guardia'],
        'p1': ['principessa'],
        'p2': ['re'],
      });
      expect(g.intent('p0', 'gioca', {'carta': 'barone', 'bersaglio': 'p1'}),
          isNull);
      expect(g.seat('p0')!.out, isTrue);
      expect(g.seat('p1')!.out, isFalse);
      expect(g.turn, 'p1');
    });

    test('il Re scambia le mani', () {
      final g = _table(2);
      g.deal();
      _hands(g, {
        'p0': ['re', 'guardia'],
        'p1': ['principessa'],
      });
      expect(g.intent('p0', 'gioca', {'carta': 're', 'bersaglio': 'p1'}),
          isNull);
      expect(g.hands['p0'], ['principessa']);
      // p1 riceve la Guardia e poi pesca la sua carta per il turno
      expect(g.hands['p1']!.first, 'guardia');
      expect(g.turn, 'p1');
      expect(g.sub, 'turn');
    });

    test('il Principe fa scartare e ripescare, e può colpire se stesso', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['principe', 'guardia'],
        'p1': ['re'],
        'p2': ['contessa'],
      });
      // p2 non è il prossimo di turno: dopo lo scambio non pesca ancora
      expect(g.intent('p0', 'gioca', {'carta': 'principe', 'bersaglio': 'p2'}),
          isNull);
      expect(g.seat('p2')!.out, isFalse);
      expect(g.hands['p2'], hasLength(1));
      expect(g.hands['p2']!.first, isNot('contessa'));
      expect(
          g.discard
              .any((d) => d['carta'] == 'contessa' && d['motivo'] == 'principe'),
          isTrue);
      expect(g.turn, 'p1');
      // ora il Principe su se stesso: scarta il Re e ne pesca un altro
      _hands(g, {'p1': ['principe', 're']});
      expect(g.intent('p1', 'gioca', {'carta': 'principe', 'bersaglio': 'p1'}),
          isNull);
      expect(g.hands['p1'], hasLength(1));
      expect(g.hands['p1']!.first, isNot('re'));
    });

    test('il Principe che fa scartare la Principessa elimina il bersaglio', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['principe', 'guardia'],
        'p1': ['principessa'],
        'p2': ['ancella'],
      });
      expect(g.intent('p0', 'gioca', {'carta': 'principe', 'bersaglio': 'p1'}),
          isNull);
      expect(g.seat('p1')!.out, isTrue);
      expect(g.hands['p1'], isEmpty);
      expect(g.turn, 'p2');
    });

    test('l\'Ancella protegge fino al turno successivo', () {
      final g = _table(2);
      g.deal();
      _hands(g, {'p0': ['ancella', 'guardia']});
      expect(g.intent('p0', 'gioca', {'carta': 'ancella'}), isNull);
      expect(g.protectedSeats, contains('p0'));
      _hands(g, {'p1': ['sacerdote', 're']});
      expect(
          g.intent('p1', 'gioca', {'carta': 'sacerdote', 'bersaglio': 'p0'}),
          contains('Ancella'));
      // senza bersaglio valido la carta si scarta e non ha effetto
      expect(g.intent('p1', 'gioca', {'carta': 'sacerdote'}), isNull);
      expect(g.turn, 'p0');
      expect(g.protectedSeats, isNot(contains('p0')));
      expect(g.privateView('p1')['sbirciata'], isNull);
    });

    test('senza bersagli validi la carta si gioca lo stesso (nessun blocco)', () {
      final g = _table(2);
      g.deal();
      _hands(g, {'p0': ['ancella', 'guardia']});
      g.intent('p0', 'gioca', {'carta': 'ancella'});
      _hands(g, {'p1': ['barone', 're']});
      final mosse = g.legalMoves('p1');
      expect(mosse, isNotEmpty);
      expect(mosse.every((m) => m['bersaglio'] == null), isTrue);
      expect(g.intent('p1', 'gioca', {'carta': 'barone'}), isNull);
      expect(g.seat('p0')!.out, isFalse);
      expect(g.action!['esito'], contains(contains('Nessun bersaglio valido')));
    });

    test('con la Contessa in mano e Re o Principe si deve giocare lei', () {
      final g = _table(2);
      g.deal();
      _hands(g, {
        'p0': ['contessa', 're'],
        'p1': ['guardia'],
      });
      expect(g.intent('p0', 'gioca', {'carta': 're', 'bersaglio': 'p1'}),
          'Con la Contessa in mano e Re o Principe devi giocare la Contessa');
      expect(g.legalMoves('p0').map((m) => m['carta']).toSet(), {'contessa'});
      expect(g.intent('p0', 'gioca', {'carta': 'contessa'}), isNull);
      expect(g.hands['p0'], ['re']);
      expect(g.turn, 'p1');
      // anche col Principe
      _hands(g, {
        'p1': ['contessa', 'principe'],
        'p0': ['guardia'],
      });
      g.turn = 'p1';
      expect(
          g.intent('p1', 'gioca', {'carta': 'principe', 'bersaglio': 'p1'}),
          'Con la Contessa in mano e Re o Principe devi giocare la Contessa');
    });

    test('chi scarta la Principessa esce dal round', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['principessa', 'guardia'],
        'p1': ['re'],
        'p2': ['ancella'],
      });
      expect(g.intent('p0', 'gioca', {'carta': 'principessa'}), isNull);
      expect(g.seat('p0')!.out, isTrue);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
      expect(g.action!['esito'], contains(contains('fuori dal round')));
    });
  });

  group('Love Letter — mazzo, round e partita', () {
    test('a mazzo finito vince la carta più alta in mano', () {
      final g = _table(2);
      g.deal();
      _hands(g, {
        'p0': ['guardia', 'contessa'],
        'p1': ['re'],
      });
      g.deck.clear();
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 'principessa'}),
          isNull);
      expect(g.lastResult!['motivo'], 'carte');
      expect(g.lastResult!['winner'], 'p0'); // Contessa 7 contro Re 6
      expect(g.lastResult!['valore'], 7);
      expect(g.seat('p0')!.score, 1);
      expect(g.sub, 'roundOver');
    });

    test('a parità di valore decide la carta più alta scartata', () {
      final g = _table(2);
      g.deal();
      _hands(g, {
        'p0': ['guardia', 'ancella'],
        'p1': ['ancella'],
      });
      g.deck.clear();
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 'principessa'}),
          isNull);
      // entrambi con l'Ancella (4) in mano: p0 ha scartato la Guardia (1)
      expect(g.lastResult!['winner'], 'p0');
      expect(g.lastResult!['motivo'], 'carte');
    });

    test('un round completo finisce e `next` apre il round dopo', () {
      final g = _table(3);
      g.deal();
      _giocaRound(g);
      expect(g.sub, 'roundOver');
      expect(g.turn, isNull);
      final vincitore = g.lastResult!['winner'] as String?;
      expect(vincitore, isNotNull);
      expect(g.seat(vincitore!)!.score, 1);
      expect(g.intent(vincitore, 'next'), isNull);
      expect(g.round, 2);
      expect(g.sub, 'turn');
      expect(g.turn, vincitore);
      expect(g.starter, vincitore);
      expect(g.discard, isEmpty);
      expect(g.removed, hasLength(1));
      expect(g.hands[vincitore], hasLength(2));
      expect(g.phase, PartyPhase.playing);
    });

    test('chi arriva ai favori previsti chiude la partita', () {
      final g = _table(2);
      g.deal();
      g.seat('p0')!.score = 6;
      _hands(g, {
        'p0': ['guardia', 'ancella'],
        'p1': ['re'],
      });
      expect(
          g.intent('p0', 'gioca',
              {'carta': 'guardia', 'bersaglio': 'p1', 'nome': 're'}),
          isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.phaseName, 'over');
      expect(g.seat('p0')!.score, 7);
      final res = g.publicView()['result'] as Map;
      expect(res['winner'], 'p0');
      expect(res['name'], 'Gioc0');
      expect(res['tokens'], 7);
      expect(g.intent('p0', 'next'), 'La partita è finita');
      expect(g.intent('p0', 'gioca', {'carta': 'guardia'}),
          'Non è il momento di giocare');
    });

    test('una partita intera giocata fino in fondo', () {
      final g = _table(2);
      g.deal();
      var giri = 0;
      while (g.phase != PartyPhase.over && giri++ < 40) {
        _giocaRound(g);
        if (g.phase == PartyPhase.over) break;
        expect(g.intent('p0', 'next'), isNull);
      }
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['winner'], isNotNull);
      expect(res['tokens'], 7);
      expect(g.seat('${res['winner']}')!.score, 7);
      _expectNoLeak(g);
    });
  });

  group('Love Letter — segreti e vista', () {
    test('all\'inizio nessuna carta è nel publicView', () {
      final g = _table(2);
      g.deal();
      final pub = jsonEncode(g.publicView());
      for (final nome in loveCards.keys) {
        expect(pub.contains('"$nome"'), isFalse, reason: '$nome è nel publicView');
      }
      _expectNoLeak(g);
    });

    test('la mano è solo nel privateView del proprietario', () {
      final g = _table(4);
      g.deal();
      for (final s in g.seats) {
        expect(_mano(g, s.id), g.hands[s.id]);
        final mio = g.privateView(s.id)['mano'] as List;
        expect(mio.length, g.hands[s.id]!.length);
        expect((mio.first as Map)['valore'], loveValue('${(mio.first as Map)['carta']}'));
        expect('${(mio.first as Map)['effetto']}', isNotEmpty);
      }
      for (final s in g.seats) {
        final pub = g.publicView()['players'] as List;
        for (final p in pub) {
          expect((p as Map).containsKey('mano'), isFalse);
          expect(p.containsKey('carta'), isFalse);
          expect(p['handCount'], isA<int>());
        }
        expect(s.id, isNotEmpty);
      }
      _expectNoLeak(g);
    });

    test('durante un round intero nessuna carta nascosta esce', () {
      final g = _table(3);
      g.deal();
      _expectNoLeak(g);
      _giocaRound(g);
      // a fine round le mani restano private
      final pub = jsonEncode(g.publicView());
      final pubblici = _cartePubbliche(g);
      for (final s in g.seats) {
        for (final c in g.hands[s.id] ?? const <String>[]) {
          if (pubblici.contains(c)) continue;
          expect(pub.contains('"$c"'), isFalse);
        }
      }
    });

    test('le giocate legali sono esposte solo a chi è di turno', () {
      final g = _table(3);
      g.deal();
      _hands(g, {
        'p0': ['guardia', 'ancella'],
        'p1': ['re'],
        'p2': ['ancella'],
      });
      final mie = (g.privateView('p0')['giocate'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(mie, isNotEmpty);
      expect(mie.map((m) => m['carta']).toSet(), {'guardia', 'ancella'});
      final guardie = mie.where((m) => m['carta'] == 'guardia').toList();
      // 2 avversari × 7 carte nominabili
      expect(guardie, hasLength(14));
      expect(guardie.map((m) => m['nome']), isNot(contains('guardia')));
      expect(guardie.map((m) => m['bersaglio']).toSet(), {'p1', 'p2'});
      expect(g.privateView('p1')['giocate'], isEmpty);
      expect((g.privateView('p0')['mano'] as List), hasLength(2));
    });
  });

  group('Love Letter — abbandoni', () {
    test('se sparisce chi è di turno la partita arriva comunque alla fine', () {
      for (final seed in [7, 11, 23, 42]) {
        final g = _table(3, seed: seed);
        g.deal();
        expect(g.turn, 'p0');
        g.eliminate('p0');
        expect(g.seat('p0')!.out, isTrue);
        expect(g.hands['p0'], isEmpty);
        expect(g.discard.map((d) => d['by']), contains('p0'));
        expect(g.turn, isNot('p0'), reason: 'seed $seed');
        expect(g.seat(g.turn!)!.out, isFalse, reason: 'seed $seed');
        _giocaFinoAllaFine(g);
      }
    });

    test('se sparisce chi non è di turno il turno resta dov\'era', () {
      final g = _table(3);
      g.deal();
      expect(g.turn, 'p0');
      g.eliminate('p2');
      expect(g.seat('p2')!.out, isTrue);
      expect(g.turn, 'p0');
      expect(g.sub, 'turn');
      _giocaFinoAllaFine(g);
    });

    test('un giocatore uscito o sconosciuto non può giocare', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p9', 'gioca', {'carta': 'guardia'}),
          'Giocatore sconosciuto');
      expect(g.intent('p9', 'next'), 'Giocatore sconosciuto');
      g.eliminate('p1');
      expect(g.intent('p1', 'gioca', {'carta': 'guardia'}),
          'Sei fuori da questo round');
      expect(g.seat('p0')!.out, isFalse);
    });
  });

  group('Love Letter — testo delle regole', () {
    test('il tutorial è in italiano e descrive tutte le carte', () {
      expect(loveLetterRules, startsWith('# Love Letter'));
      expect(loveLetterRules, contains('## Come si gioca'));
      expect(loveLetterRules, contains('## Consigli'));
      for (final nome in loveCards.keys) {
        expect(loveLetterRules.toLowerCase(), contains(nome),
            reason: 'manca $nome nel tutorial');
      }
      expect(loveCardNames(), hasLength(8));
    });
  });
}

/// The eight card names, in deck order.
List<String> loveCardNames() => loveCards.keys.toList(growable: false);
