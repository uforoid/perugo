import 'dart:convert';
import 'dart:math';

import 'package:game_wavelength/rules.dart';
import 'package:game_wavelength/wavelength.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

WavelengthGame _table(int n, {int seed = 7}) {
  final g = WavelengthGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Plays one whole round: the psychic gives the clue, then everybody else
/// sends the same estimate.
void _round(WavelengthGame g, {int valore = 50, String testo = 'un esempio'}) {
  final psychic = g.indovino!;
  expect(g.intent(psychic, 'indizio', {'testo': testo}), isNull);
  for (final s in g.estimatori) {
    expect(g.intent(s.id, 'stima', {'valore': valore}), isNull);
  }
}

void main() {
  group('Wavelength — cards and scoring table', () {
    test('at least 30 cards, all with two different non-empty labels', () {
      expect(wavelengthCards.length, greaterThanOrEqualTo(30));
      final seen = <String>{};
      for (final c in wavelengthCards) {
        expect(c.sinistra.trim(), isNotEmpty);
        expect(c.destra.trim(), isNotEmpty);
        expect(c.sinistra, isNot(c.destra));
        expect(seen.add('${c.sinistra}|${c.destra}'), isTrue);
      }
    });

    test('the scoring bands are 4/3/2/1/0 by distance', () {
      expect(puntiPerDistanza(0), 4);
      expect(puntiPerDistanza(5), 4);
      expect(puntiPerDistanza(6), 3);
      expect(puntiPerDistanza(10), 3);
      expect(puntiPerDistanza(11), 2);
      expect(puntiPerDistanza(15), 2);
      expect(puntiPerDistanza(16), 1);
      expect(puntiPerDistanza(20), 1);
      expect(puntiPerDistanza(21), 0);
      expect(puntiPerDistanza(88), 0);
    });

    test('the tutorial text is there and in Italian', () {
      expect(wavelengthRules, contains('# Wavelength'));
      expect(wavelengthRules, contains('## Come si gioca'));
      expect(wavelengthRules, contains('60 caratteri'));
    });
  });

  group('Wavelength — setup', () {
    test('deal sets up the first round and the first psychic', () {
      final g = _table(4);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'indizio');
      expect(g.phaseName, 'indizio');
      expect(g.round, 1);
      expect(g.indovino, 'p0');
      expect(g.carta, isNotNull);
      expect(g.bersaglio, inInclusiveRange(12, 88));
      expect(g.punteggio, 0);
      expect(g.media, isNull);
      for (final s in g.seats) {
        expect(s.score, 0);
        expect(s.out, isFalse);
      }
      final pub = g.publicView();
      expect(pub['obiettivo'], 20);
      expect(pub['punteggio'], 0);
      expect(pub['round'], 1);
      expect(pub['maxRounds'], 8);
      expect(pub['indovino'], 'p0');
      expect(pub['indizio'], isNull);
      expect(pub['result'], isNull);
      expect((pub['carta'] as Map)['sinistra'], g.carta!.sinistra);
      expect((pub['carta'] as Map)['destra'], g.carta!.destra);
      expect(pub['stimeAttese'], 3);
    });

    test('nobody can act before the match starts', () {
      final g = _table(3);
      expect(g.intent('p0', 'indizio', {'testo': 'ciao'}),
          'La partita non è ancora iniziata');
      expect(g.intent('p1', 'stima', {'valore': 40}),
          'La partita non è ancora iniziata');
      expect(g.intent('p1', 'prossimo'), 'La partita non è ancora iniziata');
    });

    test('an unknown action is refused', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'salta'), 'Azione sconosciuta');
    });

    test('deal can be run again for a rematch', () {
      final g = _table(3);
      g.deal();
      g.bersaglio = 50;
      _round(g, valore: 50);
      expect(g.punteggio, 4);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'indizio');
      expect(g.round, 1);
      expect(g.punteggio, 0);
      expect(g.indovino, 'p0');
      expect(g.media, isNull);
      expect(g.lastResult, isNull);
      expect(g.result, isNull);
      for (final s in g.seats) {
        expect(s.score, 0);
      }
    });
  });

  group('Wavelength — the clue', () {
    test('only the psychic may give the clue', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'indizio', {'testo': 'rosso'}),
          'Solo l\'indovino può dare l\'indizio');
      expect(g.sub, 'indizio');
      expect(g.intent('p0', 'indizio', {'testo': 'rosso'}), isNull);
      expect(g.sub, 'stima');
      expect(g.publicView()['indizio'], 'rosso');
    });

    test('an empty or blank clue is refused', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'indizio', {'testo': ''}), 'Scrivi un indizio');
      expect(g.intent('p0', 'indizio', {'testo': '   '}), 'Scrivi un indizio');
      expect(g.intent('p0', 'indizio'), 'Scrivi un indizio');
      expect(g.sub, 'indizio');
    });

    test('a clue longer than 60 characters is refused, 60 is accepted', () {
      final g = _table(3);
      g.deal();
      final long = 'a' * 61;
      expect(g.intent('p0', 'indizio', {'testo': long}),
          contains('massimo 60 caratteri'));
      expect(g.sub, 'indizio');
      final exact = 'b' * 60;
      expect(g.intent('p0', 'indizio', {'testo': exact}), isNull);
      expect(g.publicView()['indizio'], exact);
    });

    test('the clue cannot be given twice', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'indizio', {'testo': 'primo'}), isNull);
      expect(g.intent('p0', 'indizio', {'testo': 'secondo'}),
          'L\'indizio è già stato dato');
      expect(g.publicView()['indizio'], 'primo');
    });
  });

  group('Wavelength — estimates and the mean', () {
    test('the psychic cannot estimate and nobody can estimate too early', () {
      final g = _table(4);
      g.deal();
      expect(g.intent('p1', 'stima', {'valore': 40}),
          'Non è il momento di stimare');
      g.intent('p0', 'indizio', {'testo': 'un cane che abbaia'});
      expect(g.intent('p0', 'stima', {'valore': 40}), 'L\'indovino non stima');
      expect(g.intent('p9', 'stima', {'valore': 40}),
          'Giocatore sconosciuto');
    });

    test('an estimate outside 0..100 or not an integer is refused', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'indizio', {'testo': 'x'});
      expect(g.intent('p1', 'stima', {'valore': 101}), 'La stima va da 0 a 100');
      expect(g.intent('p1', 'stima', {'valore': -1}), 'La stima va da 0 a 100');
      expect(g.intent('p1', 'stima', {'valore': 55.5}),
          contains('Stima non valida'));
      expect(g.intent('p1', 'stima', {'valore': 'boh'}),
          contains('Stima non valida'));
      expect(g.intent('p1', 'stima'), contains('Stima non valida'));
      expect(g.stime, isEmpty);
    });

    test('each player estimates once', () {
      final g = _table(3);
      g.deal();
      g.intent('p0', 'indizio', {'testo': 'x'});
      expect(g.intent('p1', 'stima', {'valore': 20}), isNull);
      expect(g.intent('p1', 'stima', {'valore': 90}),
          'Hai già dato la tua stima');
      expect(g.stime['p1'], 20);
      expect(g.sub, 'stima');
    });

    test('the dial is the rounded arithmetic mean of the estimates', () {
      // 10, 20, 30, 40 -> 25
      final g = _table(5);
      g.deal();
      g.bersaglio = 25;
      g.intent('p0', 'indizio', {'testo': 'in mezzo'});
      var i = 0;
      for (final v in [10, 20, 30, 40]) {
        expect(g.intent('p${++i}', 'stima', {'valore': v}), isNull);
      }
      expect(g.media, 25);
      expect(g.sub, 'risultato');
      expect(g.publicView()['media'], 25);
      expect(g.lastResult!['distanza'], 0);
      expect(g.lastResult!['punti'], 4);

      // 10, 20 -> 15
      final g2 = _table(3);
      g2.deal();
      g2.bersaglio = 15;
      g2.intent('p0', 'indizio', {'testo': 'in mezzo'});
      g2.intent('p1', 'stima', {'valore': 10});
      g2.intent('p2', 'stima', {'valore': 20});
      expect(g2.media, 15);

      // 10, 10, 11 -> 10.33 -> 10
      final g3 = _table(4);
      g3.deal();
      g3.intent('p0', 'indizio', {'testo': 'basso'});
      g3.intent('p1', 'stima', {'valore': 10});
      g3.intent('p2', 'stima', {'valore': 10});
      g3.intent('p3', 'stima', {'valore': 11});
      expect(g3.media, 10);
    });

    test('the mean only appears once everybody has voted', () {
      final g = _table(4);
      g.deal();
      g.intent('p0', 'indizio', {'testo': 'x'});
      g.intent('p1', 'stima', {'valore': 30});
      g.intent('p2', 'stima', {'valore': 40});
      final pub = g.publicView();
      expect(pub['media'], isNull);
      expect(pub.containsKey('media'), isFalse);
      // The individual estimates are secret while the round is open: only the
      // counts are public, otherwise the last estimator could steer the mean.
      expect(pub.containsKey('stime'), isFalse);
      expect(pub['stimeRicevute'], 2);
      expect(pub['stimeAttese'], 3);
      expect(g.sub, 'stima');
      g.intent('p3', 'stima', {'valore': 50});
      expect(g.publicView()['media'], 40);
      expect(g.publicView()['stime'], {'p1': 30, 'p2': 40, 'p3': 50});
      expect(g.sub, 'risultato');
    });
  });

  group('Wavelength — scoring bands', () {
    test('every band pays what the rules say', () {
      const cases = <int, int>{
        55: 4, // d = 5
        56: 3, // d = 6
        60: 3, // d = 10
        61: 2, // d = 11
        65: 2, // d = 15
        66: 1, // d = 16
        70: 1, // d = 20
        71: 0, // d = 21
        45: 4, // d = 5, other direction
        29: 0, // d = 21, other direction
      };
      cases.forEach((dial, punti) {
        final g = _table(3);
        g.deal();
        g.bersaglio = 50;
        _round(g, valore: dial);
        expect(g.media, dial, reason: 'dial $dial');
        expect(g.lastResult!['distanza'], (dial - 50).abs());
        expect(g.lastResult!['punti'], punti, reason: 'dial $dial');
        expect(g.punteggio, punti);
        expect(g.seat('p1')!.score, punti);
        expect(g.seat('p2')!.score, punti);
      });
    });

    test('the score is mirrored on every seat and on the public total', () {
      final g = _table(4);
      g.deal();
      g.bersaglio = 88;
      _round(g, valore: 88); // d = 0 -> 4
      expect(g.punteggio, 4);
      for (final s in g.seats) {
        expect(s.score, 4);
      }
      expect(g.publicView()['punteggio'], 4);
      expect(g.publicView()['lastResult']['punti'], 4);
      g.intent('p1', 'prossimo');
      g.bersaglio = 88;
      _round(g, valore: 66); // d = 22 -> 0
      expect(g.punteggio, 4);
      for (final s in g.seats) {
        expect(s.score, 4);
      }
    });
  });

  group('Wavelength — rounds and the rotating psychic', () {
    test('prossimo is only allowed after a resolved round', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'prossimo'), 'Il round non è ancora finito');
      g.intent('p0', 'indizio', {'testo': 'x'});
      expect(g.intent('p1', 'prossimo'), 'Il round non è ancora finito');
    });

    test('the psychic role rotates by seat and wraps around', () {
      final g = _table(3);
      g.deal();
      expect(g.indovino, 'p0');
      g.bersaglio = 100; // keep the score at 0: estimate 0, d = 100
      _round(g, valore: 0);
      expect(g.sub, 'risultato');
      // Anyone may ask for the next round.
      expect(g.intent('p2', 'prossimo'), isNull);
      expect(g.round, 2);
      expect(g.sub, 'indizio');
      expect(g.indovino, 'p1');
      expect(g.intent('p0', 'indizio', {'testo': 'non tocca a me'}),
          'Solo l\'indovino può dare l\'indizio');
      g.bersaglio = 100;
      _round(g, valore: 0);
      expect(g.intent('p0', 'prossimo'), isNull);
      expect(g.indovino, 'p2');
      g.bersaglio = 100;
      _round(g, valore: 0);
      expect(g.intent('p0', 'prossimo'), isNull);
      expect(g.round, 4);
      expect(g.indovino, 'p0'); // wrapped back to the first seat
    });

    test('the estimates are reset every round', () {
      final g = _table(3);
      g.deal();
      g.bersaglio = 100;
      _round(g, valore: 0);
      expect(g.stime.length, 2);
      g.intent('p0', 'prossimo');
      expect(g.stime, isEmpty);
      expect(g.media, isNull);
      expect(g.publicView()['indizio'], isNull);
    });
  });

  group('Wavelength — end of the match', () {
    test('20 points win the match', () {
      final g = _table(4);
      g.deal();
      for (var r = 1; r <= 5; r++) {
        expect(g.phase, PartyPhase.playing);
        expect(g.round, r);
        g.bersaglio = 50;
        _round(g, valore: 50); // d = 0 -> 4 points
        expect(g.punteggio, r * 4);
        if (r < 5) expect(g.intent(g.indovino!, 'prossimo'), isNull);
      }
      expect(g.punteggio, 20);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.phaseName, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['punteggio'], 20);
      expect(res['obiettivo'], 20);
      expect(res['vittoria'], true);
      expect(res['round'], 5);
      expect(g.intent('p1', 'prossimo'), 'La partita è finita');
      expect(g.intent('p1', 'stima', {'valore': 10}), 'La partita è finita');
      expect(g.intent('p0', 'indizio', {'testo': 'x'}), 'La partita è finita');
    });

    test('the match ends after 8 rounds even without reaching 20', () {
      final g = _table(3);
      g.deal();
      for (var r = 1; r <= 8; r++) {
        expect(g.phase, PartyPhase.playing, reason: 'round $r');
        expect(g.round, r);
        g.bersaglio = 100; // estimate 0 -> d = 100 -> 0 points
        _round(g, valore: 0);
        if (r < 8) expect(g.intent('p0', 'prossimo'), isNull);
      }
      expect(g.round, 8);
      expect(g.punteggio, 0);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['punteggio'], 0);
      expect(res['obiettivo'], 20);
      expect(res['vittoria'], false);
      expect(res['round'], 8);
      expect(g.intent('p0', 'prossimo'), 'La partita è finita');
    });

    test('a nineteen-point team that runs out of rounds loses', () {
      final g = _table(3);
      g.deal();
      // Round 1: 4 points, rounds 2-7: 2 points each (d = 15), round 8: 1 point.
      g.bersaglio = 50;
      _round(g, valore: 50); // 4 -> 4
      for (var r = 2; r <= 7; r++) {
        g.intent('p0', 'prossimo');
        g.bersaglio = 50;
        _round(g, valore: 35); // d = 15 -> 2
      }
      expect(g.punteggio, 16);
      g.intent('p0', 'prossimo');
      g.bersaglio = 50;
      _round(g, valore: 30); // d = 20 -> 1
      expect(g.punteggio, 17);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vittoria'], false);
      expect(res['round'], 8);
    });
  });

  group('Wavelength — secrecy of the target', () {
    test('the target wedge is only in the psychic\'s private view', () {
      final g = _table(4);
      g.deal();
      final psychic = g.indovino!;
      final target = g.bersaglio;

      // The public view never carries the target before the reveal.
      expect(jsonEncode(g.publicView()).contains('"bersaglio"'), isFalse);

      // Only the psychic's phone gets the wedge.
      expect(g.privateView(psychic)['bersaglio'], target);
      for (final s in g.seats) {
        final encoded = jsonEncode(g.viewFor(s.id));
        if (s.id == psychic) {
          expect('"bersaglio"'.allMatches(encoded).length, 1);
        } else {
          expect(encoded.contains('"bersaglio"'), isFalse,
              reason: '${s.id} must not see the wedge');
        }
      }
      expect(g.privateView(psychic)['sonoIndovino'], true);
      expect(g.privateView('p1')['sonoIndovino'], false);

      // Still hidden while the estimates come in.
      g.intent(psychic, 'indizio', {'testo': 'un esempio'});
      g.intent('p1', 'stima', {'valore': 40});
      expect(jsonEncode(g.publicView()).contains('"bersaglio"'), isFalse);
      for (final s in g.seats) {
        final encoded = jsonEncode(g.viewFor(s.id));
        if (s.id == psychic) {
          expect('"bersaglio"'.allMatches(encoded).length, 1);
        } else {
          expect(encoded.contains('"bersaglio"'), isFalse);
        }
      }
      // Different players get different private views of the same state.
      expect(g.privateView(psychic)['bersaglio'], target);
      expect(g.privateView('p2').containsKey('bersaglio'), isFalse);
    });

    test('the wedge stays hidden when the psychic is the last to be asked', () {
      final g = _table(3);
      g.deal();
      final psychic = g.indovino!;
      g.intent(psychic, 'indizio', {'testo': 'x'});
      g.intent('p1', 'stima', {'valore': 10});
      g.intent('p2', 'stima', {'valore': 20});
      // Everything is in: now the target is revealed to everybody, together
      // with the dial.
      final pub = g.publicView();
      expect(pub['bersaglio'], g.bersaglio);
      expect(pub['media'], 15);
      expect(pub['lastResult']['bersaglio'], g.bersaglio);
      // After the reveal it is no longer anybody's private secret.
      expect(g.privateView(psychic).containsKey('bersaglio'), isFalse);
    });

    test('the individual estimates stay secret until the round is resolved', () {
      final g = _table(4);
      g.deal();
      g.intent('p0', 'indizio', {'testo': 'x'});
      g.intent('p1', 'stima', {'valore': 30});
      final pub = g.publicView();
      expect(pub.containsKey('stime'), isFalse);
      expect(pub.containsKey('media'), isFalse);
      expect(pub.containsKey('bersaglio'), isFalse);
      // A player's own estimate is in their private view, and nobody else's.
      expect(g.privateView('p1')['miaStima'], 30);
      expect(g.privateView('p2')['miaStima'], isNull);
      expect(g.privateView('p1')['possoStimare'], false);
      expect(g.privateView('p2')['possoStimare'], true);
      expect(g.privateView('p0')['possoStimare'], false);
    });
  });

  group('Wavelength — posti abbandonati e input ostili', () {
    test('eliminare l\'ultimo estimatore mancante risolve il round', () {
      final g = _table(3);
      g.deal();
      g.bersaglio = 40;
      expect(g.intent('p0', 'indizio', {'testo': 'in mezzo'}), isNull);
      expect(g.intent('p1', 'stima', {'valore': 30}), isNull);
      expect(g.sub, 'stima');
      expect(g.publicView()['stimeAttese'], 2);
      expect(g.publicView()['stimeRicevute'], 1);
      // p2 sparisce: il round non resta appeso in `stima`.
      g.eliminate('p2');
      expect(g.sub, 'risultato');
      expect(g.media, 30);
      expect(g.lastResult!['distanza'], 10);
      expect(g.lastResult!['punti'], 3);
      expect(g.publicView()['bersaglio'], 40);
      expect(g.intent('p1', 'prossimo'), isNull);
      expect(g.round, 2);
    });

    test('se l\'indovino sparisce, il ruolo passa a un posto vivo', () {
      final g = _table(3);
      g.deal();
      expect(g.indovino, 'p0');
      g.eliminate('p0');
      expect(g.sub, 'indizio');
      expect(g.indovino, 'p1');
      expect(g.publicView()['indovino'], 'p1');
      // Il nuovo indovino vede il cuneo e può scrivere l'indizio.
      expect(g.privateView('p1')['bersaglio'], g.bersaglio);
      expect(g.privateView('p1')['possoIndiziare'], true);
      expect(g.privateView('p2')['possoIndiziare'], false);
      expect(g.intent('p1', 'indizio', {'testo': 'un esempio'}), isNull);
      expect(g.sub, 'stima');
      expect(g.intent('p2', 'stima', {'valore': 50}), isNull);
      expect(g.sub, 'risultato');
    });

    test('un indovino sparito senza preavviso non blocca l\'indizio', () {
      final g = _table(3);
      g.deal();
      // Stato in cui l'indovino è già fuori (nessun hook chiamato).
      g.seat('p0')!.out = true;
      expect(g.intent('p1', 'indizio', {'testo': 'ciao'}), isNull);
      expect(g.indovino, 'p1');
      expect(g.sub, 'stima');
      expect(g.indovino, isNot('p0'));
    });

    test('un posto eliminato non stima', () {
      final g = _table(4);
      g.deal();
      expect(g.intent('p0', 'indizio', {'testo': 'x'}), isNull);
      expect(g.intent('p1', 'stima', {'valore': 20}), isNull);
      g.eliminate('p2');
      expect(g.intent('p2', 'stima', {'valore': 30}), 'Sei fuori dalla partita');
      expect(g.stime.containsKey('p2'), isFalse);
      expect(g.sub, 'stima');
      expect(g.intent('p9', 'stima', {'valore': 30}), 'Giocatore sconosciuto');
      expect(g.intent('p3', 'stima', {'valore': 30}), isNull);
      expect(g.sub, 'risultato');
      expect(g.media, 25, reason: 'la stima del posto eliminato non entra');
    });

    test('le stime restano segrete finché il round non è risolto', () {
      final g = _table(4);
      g.deal();
      expect(g.intent('p0', 'indizio', {'testo': 'x'}), isNull);
      expect(g.intent('p1', 'stima', {'valore': 60}), isNull);
      expect(g.intent('p2', 'stima', {'valore': 20}), isNull);
      expect(jsonEncode(g.publicView()).contains('"stime"'), isFalse);
      expect(g.publicView()['stimeRicevute'], 2);
      expect(g.publicView()['stimeAttese'], 3);
      expect(g.privateView('p2')['miaStima'], 20);
      expect(g.privateView('p3')['miaStima'], isNull);
      expect(g.intent('p3', 'stima', {'valore': 40}), isNull);
      expect(g.publicView()['stime'], {'p1': 60, 'p2': 20, 'p3': 40});
      expect(g.publicView()['media'], 40);
    });

    test('stime non finite o non intere non fanno esplodere intent', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'indizio', {'testo': 'x'}), isNull);
      for (final cattiva in <dynamic>[
        double.infinity,
        double.negativeInfinity,
        double.nan,
        12.5,
        'Infinity',
        'NaN',
        'boh',
      ]) {
        expect(g.intent('p1', 'stima', {'valore': cattiva}),
            contains('Stima non valida'),
            reason: 'stima $cattiva');
      }
      expect(g.stime, isEmpty);
      expect(g.intent('p1', 'stima', {'valore': '40'}), isNull);
      expect(g.stime['p1'], 40);
    });

    test('l\'indovino gira fra i posti vivi, senza salti né doppioni', () {
      final g = _table(4);
      g.deal();
      expect(g.indovino, 'p0');
      g.bersaglio = 100; // stime a 0 -> 0 punti: la partita continua
      _round(g, valore: 0);
      expect(g.intent('p1', 'prossimo'), isNull);
      expect(g.indovino, 'p1');
      // p0 sparisce quando il ruolo è già passato a p1.
      g.eliminate('p0');
      _round(g, valore: 0);
      expect(g.intent('p2', 'prossimo'), isNull);
      expect(g.indovino, 'p2', reason: 'il primo vivo dopo p1');
      g.bersaglio = 100;
      _round(g, valore: 0);
      expect(g.intent('p2', 'prossimo'), isNull);
      expect(g.indovino, 'p3');
      g.bersaglio = 100;
      _round(g, valore: 0);
      expect(g.intent('p2', 'prossimo'), isNull);
      expect(g.indovino, 'p1', reason: 'giro completo sui tre posti vivi');
    });
  });
}
