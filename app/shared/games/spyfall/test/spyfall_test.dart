import 'dart:convert';
import 'dart:math';

import 'package:game_spyfall/spyfall.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

SpyfallGame _table(int n, {int seed = 11}) {
  final g = SpyfallGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// The spy, read from the private views (the public state never says it).
String _spia(SpyfallGame g) =>
    g.seats.firstWhere((s) => g.privateView(s.id)['ruolo'] == 'spia').id;

/// The first player who is not the spy.
String _innocente(SpyfallGame g, {String? tranne}) => g.seats
    .firstWhere((s) => s.id != g.spia && s.id != tranne)
    .id;

/// Everybody votes for [bersaglio] (a seat id or 'nessuno').
void _votanoTutti(SpyfallGame g, String bersaglio) {
  for (final s in g.seats) {
    g.intent(s.id, 'voto', {'bersaglio': bersaglio});
  }
}

void main() {
  group('Spyfall — setup', () {
    test('deal picks one location and one spy, clock at 6 minutes', () {
      final g = _table(5);
      expect(g.phase, PartyPhase.lobby);
      expect(g.usesClock, true);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turno');
      expect(g.phaseName, 'turno');
      expect(g.timeLeft, 360);
      expect(spyfallLuoghi, hasLength(22));
      expect(spyfallLuoghi, contains('Università'));
      expect(spyfallLuoghi, contains('Casinò'));
      expect(g.luogo, isNotNull);
      expect(spyfallLuoghi, contains(g.luogo));
      expect(g.spia, isNotNull);

      final spia = _spia(g);
      for (final s in g.seats) {
        final me = g.privateView(s.id);
        if (s.id == spia) {
          expect(me['ruolo'], 'spia');
          expect(me['luogo'], isNull);
          expect(me['luoghi'], hasLength(22));
          expect(me['luoghi'], contains(g.luogo));
        } else {
          expect(me['ruolo'], 'giocatore');
          expect(me['luogo'], g.luogo);
          expect(me['luoghi'], isNull);
        }
      }
      expect(_spia(g), spia);
    });

    test('the public view carries the clock and the votes, never the secrets',
        () {
      final g = _table(4);
      g.deal();
      final pub = g.publicView();
      expect(pub['timeLeft'], 360);
      expect(pub['durata'], 360);
      expect(pub['hannoVotato'], 0);
      expect(pub['devonoVotare'], 4);
      expect(pub.containsKey('luogo'), false);
      expect(pub.containsKey('spia'), false);
      expect(pub.containsKey('voti'), false);
      expect(pub['result'], isNull);
    });

    test('nobody can act before the match starts', () {
      final g = _table(4);
      expect(g.intent('p0', 'accusa'), 'La partita non è ancora iniziata');
      expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}),
          'La partita non è ancora iniziata');
      expect(g.intent('p0', 'indovina', {'luogo': 'Cinema'}),
          'La partita non è ancora iniziata');
    });

    test('an unknown intent is refused in Italian', () {
      final g = _table(4);
      g.deal();
      expect(g.intent('p0', 'prossimo'), 'Azione sconosciuta');
    });

    test('deal can be run again for a rematch', () {
      final g = _table(4);
      g.deal();
      g.tick(const Duration(seconds: 400));
      expect(g.phase, PartyPhase.over);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turno');
      expect(g.timeLeft, 360);
      expect(g.voti, isEmpty);
      expect(g.accusatore, isNull);
      expect(g.result, isNull);
      expect(g.publicView()['result'], isNull);
      expect(g.round, 2);
    });
  });

  group('Spyfall — the clock', () {
    test('the countdown is public and runs one second per tick', () {
      final g = _table(4);
      g.deal();
      g.tick(const Duration(seconds: 1));
      expect(g.timeLeft, 359);
      expect(g.publicView()['timeLeft'], 359);
      g.tick(const Duration(seconds: 59));
      expect(g.timeLeft, 300);
      expect(g.phase, PartyPhase.playing);
    });

    test('when the clock reaches zero the spy wins', () {
      final g = _table(4);
      g.deal();
      g.tick(const Duration(seconds: 359));
      expect(g.timeLeft, 1);
      expect(g.phase, PartyPhase.playing);
      g.tick(const Duration(seconds: 1));
      expect(g.timeLeft, 0);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'spia');
      expect(res['spia'], g.spia);
      expect(res['luogo'], g.luogo);
      expect('${res['motivo']}', contains('Tempo scaduto'));
    });

    test('the clock keeps running while a vote is open', () {
      final g = _table(4);
      g.deal();
      g.tick(const Duration(seconds: 30));
      expect(g.timeLeft, 330);
      expect(g.intent('p1', 'accusa'), isNull);
      expect(g.sub, 'voto');
      // A second accusation cannot open a second vote.
      expect(g.intent('p2', 'accusa'), 'La votazione è già aperta');
      // The countdown must not freeze: a table that never votes still ends.
      g.tick(const Duration(seconds: 10));
      expect(g.timeLeft, 320);
      expect(g.publicView()['timeLeft'], 320);
      g.tick(const Duration(seconds: 319));
      expect(g.timeLeft, 1);
      expect(g.phase, PartyPhase.playing);
      g.tick(const Duration(seconds: 1));
      expect(g.timeLeft, 0);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'spia');
      expect('${res['motivo']}', contains('Tempo scaduto'));
    });

    test('the clock stops once the match is over', () {
      final g = _table(4);
      g.deal();
      final spia = _spia(g);
      expect(g.intent(spia, 'indovina', {'luogo': g.luogo}), isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.timeLeft, 360);
      g.tick(const Duration(seconds: 10));
      expect(g.timeLeft, 360);
      expect(g.phase, PartyPhase.over);
    });
  });

  group('Spyfall — accusation and vote', () {
    test('any player may accuse, and only during the turn', () {
      final g = _table(4);
      g.deal();
      expect(g.privateView('p3')['puoAccusare'], true);
      expect(g.intent('p3', 'accusa'), isNull);
      expect(g.sub, 'voto');
      expect(g.accusatore, 'p3');
      expect(g.privateView('p3')['puoAccusare'], false);
      expect(g.privateView('p0')['puoVotare'], true);
      expect(g.intent('nessuno', 'accusa'), 'Giocatore sconosciuto');
    });

    test('everybody must vote, and only once', () {
      final g = _table(4);
      g.deal();
      expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}),
          'Non c\'è una votazione in corso');
      g.intent('p0', 'accusa');
      expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}), isNull);
      expect(g.intent('p0', 'voto', {'bersaglio': 'p2'}), 'Hai già votato');
      expect(g.publicView()['hannoVotato'], 1);
      expect(g.privateView('p0')['puoVotare'], false);
      expect(g.privateView('p1')['puoVotare'], true);
      expect(g.sub, 'voto');
      // A target that is not a seat is refused.
      expect(g.intent('p1', 'voto', {'bersaglio': 'Marte'}),
          'Bersaglio non valido');
      expect(g.intent('p1', 'voto', {}), 'Scegli chi accusare');
      expect(g.intent('p1', 'voto', {'bersaglio': 'nessuno'}), isNull);
      expect(g.sub, 'voto');
      expect(g.intent('p2', 'voto', {'bersaglio': 'nessuno'}), isNull);
      expect(g.sub, 'voto');
      expect(g.intent('p3', 'voto', {'bersaglio': 'nessuno'}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      // p1 was the only one accused: right target wins for the players,
      // a wrong one frees the spy.
      expect(res['vincitore'], g.spia == 'p1' ? 'giocatori' : 'spia');
      expect(res['voti'],
          {'p0': 'p1', 'p1': 'nessuno', 'p2': 'nessuno', 'p3': 'nessuno'});
    });

    test('accusing the real spy makes the players win', () {
      final g = _table(5);
      g.deal();
      final spia = _spia(g);
      g.intent('p0', 'accusa');
      _votanoTutti(g, spia);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'giocatori');
      expect(res['spia'], spia);
      expect(res['luogo'], g.luogo);
      expect('${res['motivo']}', contains('scoperto la spia'));
    });

    test('the spy is accused by a simple majority, not only unanimously', () {
      final g = _table(4);
      g.deal();
      final spia = _spia(g);
      final innocente = _innocente(g);
      g.intent('p0', 'accusa');
      expect(g.intent('p0', 'voto', {'bersaglio': spia}), isNull);
      expect(g.intent('p1', 'voto', {'bersaglio': spia}), isNull);
      expect(g.intent('p2', 'voto', {'bersaglio': innocente}), isNull);
      expect(g.sub, 'voto');
      expect(g.intent('p3', 'voto', {'bersaglio': 'nessuno'}), isNull);
      expect(g.phase, PartyPhase.over);
      expect((g.publicView()['result'] as Map)['vincitore'], 'giocatori');
    });

    test('accusing an innocent makes the spy win', () {
      final g = _table(4);
      g.deal();
      final innocente = _innocente(g);
      g.intent('p0', 'accusa');
      _votanoTutti(g, innocente);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'spia');
      expect(res['spia'], g.spia);
      expect('${res['motivo']}', contains('innocente'));
    });

    test('a tie in the vote makes the spy win', () {
      final g = _table(4);
      g.deal();
      final a = _innocente(g);
      final b = _innocente(g, tranne: a);
      g.intent('p0', 'accusa');
      expect(g.intent('p0', 'voto', {'bersaglio': a}), isNull);
      expect(g.intent('p1', 'voto', {'bersaglio': a}), isNull);
      expect(g.intent('p2', 'voto', {'bersaglio': b}), isNull);
      expect(g.sub, 'voto');
      expect(g.intent('p3', 'voto', {'bersaglio': b}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'spia');
      expect('${res['motivo']}', contains('parità'));
    });

    test('a player who is out of the game does not block the vote', () {
      final g = _table(4);
      g.deal();
      final spia = _spia(g);
      // The seat that drops out is not the spy: voting an out seat is refused.
      final fuori = g.seats.firstWhere((s) => s.id != spia).id;
      g.eliminate(fuori);
      expect(g.intent(fuori, 'accusa'), 'Sei fuori dalla partita');
      expect(g.intent(g.votanti.first.id, 'accusa'), isNull);
      expect(g.intent(fuori, 'voto', {'bersaglio': spia}),
          'Sei fuori dalla partita');
      expect(g.publicView()['devonoVotare'], 3);
      for (final s in g.votanti.toList()) {
        expect(g.intent(s.id, 'voto', {'bersaglio': spia}), isNull);
      }
      expect(g.phase, PartyPhase.over);
      expect((g.publicView()['result'] as Map)['vincitore'], 'giocatori');
    });

    test('a vote for a seat that left the table is refused', () {
      final g = _table(5);
      g.deal();
      g.eliminate('p4');
      expect(g.intent('p0', 'accusa'), isNull);
      expect(g.intent('p0', 'voto', {'bersaglio': 'p4'}),
          'Gioc4 non è più in gioco');
      expect(g.voti.containsKey('p0'), isFalse);
      expect(g.intent('p4', 'voto', {'bersaglio': 'p1'}),
          'Sei fuori dalla partita');
      expect(g.sub, 'voto');
    });

    test('a vote closes when the last voters are eliminated', () {
      final g = _table(5);
      g.deal();
      final spia = _spia(g);
      expect(g.intent('p0', 'accusa'), isNull);
      // Three of the five vote the spy.
      for (final id in ['p0', 'p1', 'p2']) {
        expect(g.intent(id, 'voto', {'bersaglio': spia}), isNull);
      }
      expect(g.sub, 'voto');
      // The two who never voted drop out: the count must close anyway.
      g.eliminate('p3');
      expect(g.sub, 'voto');
      g.eliminate('p4');
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'giocatori');
      expect(res['spia'], spia);
    });

    test('nobody can vote or accuse after the match is over', () {
      final g = _table(4);
      g.deal();
      g.tick(const Duration(seconds: 400));
      expect(g.intent('p0', 'accusa'), 'La partita è finita');
      expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}), 'La partita è finita');
      expect(g.intent(_spia(g), 'indovina', {'luogo': g.luogo}),
          'La partita è finita');
    });
  });

  group('Spyfall — the spy\'s guess', () {
    test('the spy naming the right location wins on the spot', () {
      final g = _table(6);
      g.deal();
      final spia = _spia(g);
      expect(g.privateView(spia)['puoIndovinare'], true);
      expect(g.privateView(_innocente(g))['puoIndovinare'], false);
      expect(g.intent(spia, 'indovina', {'luogo': g.luogo}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'spia');
      expect(res['luogo'], g.luogo);
      expect('${res['motivo']}', contains('indovinato'));
    });

    test('the spy naming the wrong location loses', () {
      final g = _table(4);
      g.deal();
      final spia = _spia(g);
      final sbagliato =
          spyfallLuoghi.firstWhere((l) => l != g.luogo);
      expect(g.intent(spia, 'indovina', {'luogo': sbagliato}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'giocatori');
      expect('${res['motivo']}', contains('sbagliato'));
    });

    test('only the spy may guess, and only with a real location', () {
      final g = _table(4);
      g.deal();
      final spia = _spia(g);
      final altro = _innocente(g);
      expect(g.intent(altro, 'indovina', {'luogo': g.luogo}),
          'Solo la spia può indovinare il luogo');
      expect(g.intent(spia, 'indovina', {'luogo': 'Marte'}), 'Luogo non valido');
      expect(g.intent(spia, 'indovina', {}), 'Luogo non valido');
      expect(g.phase, PartyPhase.playing);
    });

    test('the spy may also guess while the vote is open', () {
      final g = _table(4);
      g.deal();
      final spia = _spia(g);
      g.intent('p0', 'accusa');
      g.intent('p0', 'voto', {'bersaglio': spia});
      expect(g.sub, 'voto');
      expect(g.intent(spia, 'indovina', {'luogo': g.luogo}), isNull);
      expect(g.phase, PartyPhase.over);
      expect((g.publicView()['result'] as Map)['vincitore'], 'spia');
    });
  });

  group('Spyfall — secrecy', () {
    test('the public view never contains the location', () {
      for (var seed = 1; seed <= 12; seed++) {
        final g = _table(5, seed: seed);
        g.deal();
        final pub = jsonEncode(g.publicView());
        expect(pub.contains('${g.luogo}'), false,
            reason: 'seed $seed leaks ${g.luogo}');
        expect(pub.contains('"spia"'), false);
      }
    });

    test('the spy\'s view gives away nothing about which place it is', () {
      final g = _table(5);
      g.deal();
      final spia = _spia(g);
      // Re-point the location to every possible place: the spy's view is the
      // same 22-name list every time, so nothing in it singles out the answer.
      final viste = <String>{};
      for (final l in spyfallLuoghi) {
        g.luogo = l;
        viste.add(jsonEncode(g.privateView(spia)));
      }
      expect(viste, hasLength(1));
      final me = g.privateView(spia);
      expect(me['ruolo'], 'spia');
      expect(me['luogo'], isNull);
      expect(me.containsKey('luogo'), true);
      expect(me['luoghi'], spyfallLuoghi);
      // The true place shows up once only, as a line of the list.
      final meJson = jsonEncode(me);
      expect(RegExp(RegExp.escape('${g.luogo}')).allMatches(meJson).length, 1);
    });

    test('a non-spy sees the location once and nothing about the spy', () {
      final g = _table(6);
      g.deal();
      final spia = _spia(g);
      for (final s in g.seats) {
        if (s.id == spia) continue;
        final view = jsonEncode(g.viewFor(s.id));
        // the place appears only in this player's own private card
        expect(RegExp(RegExp.escape('${g.luogo}')).allMatches(view).length, 1);
        final me = g.privateView(s.id);
        expect(me['ruolo'], 'giocatore');
        expect(me['luogo'], g.luogo);
        expect(me.containsKey('luoghi'), false);
        expect(me.containsKey('spia'), false);
        expect((g.viewFor(s.id)['public'] as Map).containsKey('spia'), false);
        expect((g.viewFor(s.id)['public'] as Map).containsKey('luogo'), false);
      }
    });

    test('votes stay secret until the match is over', () {
      final g = _table(4);
      g.deal();
      g.intent('p0', 'accusa');
      final bersaglio = _innocente(g);
      expect(g.intent('p0', 'voto', {'bersaglio': bersaglio}), isNull);
      // p2 sees that p0 voted, but not for whom.
      final pub = jsonEncode(g.publicView());
      expect(pub.contains('"voti"'), false);
      expect(pub.contains('"votato"'), false);
      expect(g.privateView('p2')['votato'], isNull);
      expect(g.privateView('p0')['votato'], bersaglio);
      final players = (g.publicView()['players'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      final p0 = players.firstWhere((p) => p['id'] == 'p0');
      final p2 = players.firstWhere((p) => p['id'] == 'p2');
      expect(p0['haVotato'], true);
      expect(p2['haVotato'], false);
      expect(p0.keys.toSet(),
          {'id', 'name', 'connected', 'out', 'haVotato'});
      // No private view but the spy's own says who the spy is.
      for (final s in g.seats) {
        final me = jsonEncode(g.privateView(s.id));
        if (s.id == g.spia) {
          expect(me.contains('"spia"'), true);
        } else {
          expect(me.contains('"spia"'), false);
        }
      }
    });

    test('a phone that is not seated gets no location at all', () {
      final g = _table(5);
      g.deal();
      // The host phone asks viewFor('host') without holding a seat.
      expect(g.privateView('not_a_player')['luogo'], isNull);
      expect(g.privateView('not_a_player'), isEmpty);
      expect(g.privateView('host')['luogo'], isNull);
      expect(g.privateView('host')['ruolo'], isNull);
      expect(jsonEncode(g.viewFor('host')).contains('${g.luogo}'), isFalse);
      // A seated player still gets the place, the spy still does not.
      expect(g.privateView(_innocente(g))['luogo'], g.luogo);
      expect(g.privateView(_spia(g))['luogo'], isNull);
    });

    test('the whole match is revealed once it is over', () {
      final g = _table(4);
      g.deal();
      final spia = _spia(g);
      final luogo = g.luogo;
      g.intent('p0', 'accusa');
      _votanoTutti(g, spia);
      final res = g.publicView()['result'] as Map;
      expect(res['spia'], spia);
      expect(res['luogo'], luogo);
      expect(res['vincitore'], 'giocatori');
      expect(res['voti'], isNotEmpty);
    });
  });
}
