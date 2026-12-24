import 'dart:convert';
import 'dart:math';

import 'package:game_coup/coup.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

CoupGame _tavolo(int n, {int seed = 7}) {
  final g = CoupGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Forza la mano di un giocatore (serve per giocare i casi limite).
void _mano(CoupGame g, String chi, List<String> ruoli) {
  g.mani[chi] = [
    for (var i = 0; i < ruoli.length; i++)
      Carta(id: '$chi-ffff$i-x', role: ruoli[i]),
  ];
}

/// Mette tante carte nel mazzo (per non farlo finire nei test lunghi).
void _rifornisci(CoupGame g, [int n = 6]) {
  for (var i = 0; i < n; i++) {
    g.deck.add(Carta(id: 'r$i', role: 'duca'));
  }
}

void _monete(CoupGame g, String chi, int n) {
  g.monete[chi] = n;
}

List<String> _ruoliInMano(CoupGame g, String chi) =>
    (g.privateView(chi)['carte'] as List).map((c) => '${c['role']}').toList();

/// Gioca una mossa legale qualunque per chi deve muoversi in questo momento.
String? _mossa(CoupGame g) {
  final w = g.publicView()['waiting'] as String?;
  if (w == null) return 'nessuno in attesa';
  switch (g.sub) {
    case 'turn':
      final carte = _ruoliInMano(g, w);
      final monete = g.monete[w] ?? 0;
      final players =
          (g.publicView()['players'] as List).map((e) => (e as Map)).toList();
      final avversari = players
          .where((p) => p['id'] != w && p['out'] != true && (p['cards'] as int) > 0)
          .toList();
      if (avversari.isEmpty) return 'nessun avversario';
      final tgt = '${avversari.first['id']}';
      if (monete >= CoupGame.costoColpo) {
        return g.intent(w, 'azione', {'tipo': 'colpo', 'bersaglio': tgt});
      }
      if (monete >= CoupGame.costoAssassinio && carte.contains('killer')) {
        return g.intent(w, 'azione', {'tipo': 'assassinio', 'bersaglio': tgt});
      }
      if (carte.contains('duca')) {
        return g.intent(w, 'azione', {'tipo': 'tassa'});
      }
      return g.intent(w, 'azione', {'tipo': 'reddito'});
    case 'sfida':
    case 'blocco':
    case 'sfidaBlocco':
      return g.intent(w, 'passa');
    case 'perdi':
      return g.intent(w, 'perdi', {'carta': 0});
    case 'scambio':
      final ids =
          (g.privateView(w)['carte'] as List).map((c) => '${c['id']}').toList();
      return g.intent(w, 'tieni', {'carte': ids});
    default:
      return 'fase sconosciuta ${g.sub}';
  }
}

/// Porta la partita fino alla fine, una mossa legale alla volta.
void _giocaFinoAllaFine(CoupGame g, {int passiMax = 4000}) {
  var passi = 0;
  while (g.phase == PartyPhase.playing && passi++ < passiMax) {
    final err = _mossa(g);
    expect(err, isNull, reason: 'mossa rifiutata in ${g.sub}: $err');
  }
  expect(g.phase, PartyPhase.over, reason: 'la partita non è finita');
}

void main() {
  group('Coup — preparazione', () {
    test('deal dà 2 carte coperte e 2 monete a testa', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turn');
      expect(g.phaseName, 'turn');
      expect(g.turn, 'p0');
      expect(g.waiting, 'p0');
      expect(g.deck.length, 15 - 8);
      for (var i = 0; i < 4; i++) {
        expect((g.privateView('p$i')['carte'] as List).length, 2);
        expect(g.monete['p$i'], 2);
        expect(g.publicView()['scarti'], isEmpty);
        expect(g.seat('p$i')!.out, isFalse);
      }
      final pub = g.publicView()['players'] as List;
      expect(pub.length, 4);
      expect(pub.every((p) => (p as Map)['cards'] == 2), isTrue);
      expect(pub.every((p) => (p as Map)['coins'] == 2), isTrue);
    });

    test('il mazzo contiene 3 copie di ogni ruolo', () {
      final g = _tavolo(3);
      g.deal();
      final tutti = <String>[];
      for (final s in g.seats) {
        tutti.addAll(_ruoliInMano(g, s.id));
      }
      tutti.addAll(g.deck.map((c) => c.role));
      expect(tutti.length, 15);
      for (final r in CoupGame.ruoli) {
        expect(tutti.where((x) => x == r).length, 3, reason: 'ruolo $r');
      }
    });

    test('nessuno può agire prima dell\'inizio', () {
      final g = _tavolo(3);
      expect(g.intent('p0', 'azione', {'tipo': 'reddito'}),
          'La partita non è ancora iniziata');
      expect(g.intent('p0', 'passa'), 'La partita non è ancora iniziata');
    });

    test('deal si può ripetere: la rivincita azzera tutto', () {
      final g = _tavolo(3);
      g.deal();
      g.intent('p0', 'azione', {'tipo': 'reddito'});
      g.intent('p1', 'azione', {'tipo': 'reddito'});
      expect(g.turn, 'p2');
      g.deal();
      expect(g.turn, 'p0');
      expect(g.sub, 'turn');
      expect(g.scarti, isEmpty);
      expect(g.log.length, 1);
      for (var i = 0; i < 3; i++) {
        expect(g.monete['p$i'], 2);
        expect((g.privateView('p$i')['carte'] as List).length, 2);
      }
      expect(g.deck.length, 15 - 6);
    });
  });

  group('Coup — azioni', () {
    test('non si può agire fuori dal proprio turno', () {
      final g = _tavolo(3);
      g.deal();
      expect(g.intent('p1', 'azione', {'tipo': 'reddito'}), 'Non è il tuo turno');
      expect(g.intent('p1', 'passa'), 'Non c\'è nulla da passare');
    });

    test('azione sconosciuta e azioni in fasi sbagliate sono rifiutate', () {
      final g = _tavolo(3);
      g.deal();
      expect(g.intent('p0', 'azione', {'tipo': 'balla'}), 'Azione sconosciuta');
      expect(g.intent('p0', 'brindisi'), 'Azione sconosciuta');
      expect(g.intent('p0', 'perdi', {'carta': 0}), 'Non c\'è nulla da perdere');
      expect(g.intent('p0', 'blocca', {'ruolo': 'duca'}),
          'Non è il momento di bloccare');
    });

    test('reddito: +1 moneta, non sfidabile, passa il turno', () {
      final g = _tavolo(3);
      g.deal();
      expect(g.intent('p0', 'azione', {'tipo': 'reddito'}), isNull);
      expect(g.monete['p0'], 3);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
      expect(g.waiting, 'p1');
      expect(g.publicView()['azione'], isNull);
    });

    test('aiuto: +2 monete se nessuno blocca, e apre la finestra di blocco',
        () {
      final g = _tavolo(3);
      g.deal();
      expect(g.intent('p0', 'azione', {'tipo': 'aiuto'}), isNull);
      expect(g.sub, 'blocco');
      expect(g.waiting, 'p1');
      expect(g.publicView()['coda'], ['p1', 'p2']);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.waiting, 'p2');
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.monete['p0'], 4);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
    });

    test('tassa: dichiara il Duca e apre la finestra di sfida', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['duca', 'contessa']);
      expect(g.intent('p0', 'azione', {'tipo': 'tassa'}), isNull);
      expect(g.sub, 'sfida');
      expect(g.waiting, 'p1');
      expect(g.publicView()['azione']['ruolo'], 'duca');
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      // la tassa non si blocca: si risolve subito
      expect(g.monete['p0'], 5);
      expect(g.turn, 'p1');
    });

    test('colpo di Stato: costa 7, non si sfida e non si blocca', () {
      final g = _tavolo(3);
      g.deal();
      _monete(g, 'p0', 6);
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'}),
          'Il Colpo di Stato costa 7 monete');
      _monete(g, 'p0', 7);
      expect(g.intent('p0', 'azione', {'tipo': 'colpo'}), 'Scegli un bersaglio');
      expect(
          g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p0'}),
          'Non puoi prendere di mira te stesso');
      expect(
          g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p9'}),
          'Bersaglio non valido');
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'}),
          isNull);
      expect(g.monete['p0'], 0);
      // nessuna finestra di sfida o di blocco: si perde subito l'influenza
      expect(g.sub, 'perdi');
      expect(g.waiting, 'p1');
      expect(g.intent('p0', 'perdi', {'carta': 0}), 'Non tocca a te');
      expect(g.intent('p1', 'perdi', {'carta': 0}), isNull);
      expect((g.privateView('p1')['carte'] as List).length, 1);
      expect(g.scarti.length, 1);
      expect(g.turn, 'p1');
    });

    test('con 10 o più monete il colpo di Stato è obbligatorio', () {
      final g = _tavolo(3);
      g.deal();
      _monete(g, 'p0', 10);
      expect(g.intent('p0', 'azione', {'tipo': 'reddito'}),
          'Con 10 o più monete devi fare un Colpo di Stato');
      expect(g.intent('p0', 'azione', {'tipo': 'tassa'}),
          'Con 10 o più monete devi fare un Colpo di Stato');
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p2'}),
          isNull);
      expect(g.sub, 'perdi');
    });

    test('con 7 monete il colpo è facoltativo', () {
      final g = _tavolo(3);
      g.deal();
      _monete(g, 'p0', 7);
      expect(g.intent('p0', 'azione', {'tipo': 'reddito'}), isNull);
      expect(g.monete['p0'], 8);
    });

    test('assassinio: costa 3 e il bersaglio può bloccare con la Contessa', () {
      final g = _tavolo(3);
      g.deal();
      _monete(g, 'p0', 2);
      expect(g.intent('p0', 'azione', {'tipo': 'assassinio', 'bersaglio': 'p1'}),
          'L\'Assassinio costa 3 monete');
      _monete(g, 'p0', 3);
      expect(g.intent('p0', 'azione', {'tipo': 'assassinio', 'bersaglio': 'p1'}),
          isNull);
      expect(g.monete['p0'], 0);
      expect(g.sub, 'sfida');
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.sub, 'blocco');
      expect(g.waiting, 'p1');
      expect(g.intent('p1', 'blocca', {'ruolo': 'duca'}),
          'Questo ruolo non blocca l\'azione');
      expect(g.intent('p1', 'blocca', {'ruolo': 'contessa'}), isNull);
      expect(g.sub, 'sfidaBlocco');
      // tocca a p2, poi a chi ha dichiarato l'azione
      expect(g.publicView()['coda'], ['p2', 'p0']);
      expect(g.waiting, 'p2');
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.waiting, 'p0');
    });

    test('ruba: prende al massimo quello che il bersaglio ha', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['capitano', 'contessa']);
      _monete(g, 'p1', 1);
      expect(g.intent('p0', 'azione', {'tipo': 'ruba', 'bersaglio': 'p1'}),
          isNull);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      // finestra di blocco: nessuno blocca
      expect(g.sub, 'blocco');
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.monete['p1'], 0);
      expect(g.monete['p0'], 3);
      // p1 e p2 passano il turno, poi p0 ruba di nuovo
      expect(g.intent('p1', 'azione', {'tipo': 'reddito'}), isNull);
      expect(g.intent('p2', 'azione', {'tipo': 'reddito'}), isNull);
      // con 5 monete ne prende 2
      _monete(g, 'p1', 5);
      _mano(g, 'p1', ['contessa', 'duca']);
      expect(g.intent('p0', 'azione', {'tipo': 'ruba', 'bersaglio': 'p1'}),
          isNull);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.monete['p1'], 3);
      expect(g.monete['p0'], 5);
    });

    test('scambio: pesca 2 carte, tiene le sue e rimette le altre', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['ambasciatore', 'contessa']);
      final mazzoPrima = g.deck.length;
      expect(g.intent('p0', 'azione', {'tipo': 'scambio'}), isNull);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.sub, 'scambio');
      expect(g.waiting, 'p0');
      final pescate = g.privateView('p0')['pescate'] as List;
      expect(pescate.length, 2);
      // gli altri non vedono le carte pescate
      expect(g.privateView('p1').containsKey('pescate'), isFalse);
      final mie = g.privateView('p0')['carte'] as List;
      final scelte = [for (final c in mie) c['id']];
      expect(g.intent('p1', 'tieni', {'carte': scelte}), 'Non tocca a te');
      expect(g.intent('p0', 'tieni', {'carte': [scelte.first]}),
          'Devi tenere esattamente 2 carte');
      expect(g.intent('p0', 'tieni', {'carte': ['c99', 'c98']}),
          'Carta non disponibile');
      expect(g.intent('p0', 'tieni', {'carte': scelte}), isNull);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
      expect(_ruoliInMano(g, 'p0'), ['ambasciatore', 'contessa']);
      expect(g.deck.length, mazzoPrima);
    });

    test('scambio: si possono tenere le carte appena pescate', () {
      final g = _tavolo(2, seed: 3);
      g.deal();
      _mano(g, 'p0', ['contessa', 'killer']);
      _rifornisci(g);
      g.intent('p0', 'azione', {'tipo': 'scambio'});
      g.intent('p1', 'passa'); // sfida: passa
      expect(g.sub, 'scambio');
      final pescate = g.privateView('p0')['pescate'] as List;
      final ids = [for (final c in pescate) '${c['id']}'];
      expect(g.intent('p0', 'tieni', {'carte': ids}), isNull);
      expect(_ruoliInMano(g, 'p0').length, 2);
      expect(g.sub, 'turn');
    });

    test('un bersaglio del tipo sbagliato viene rifiutato, non lancia', () {
      final g = _tavolo(3);
      g.deal();
      _monete(g, 'p0', 7);
      for (final tipo in ['colpo', 'assassinio', 'ruba']) {
        for (final cattivo in <dynamic>[1, ['p1'], {'id': 'p1'}, true, 2.5]) {
          String? err;
          expect(
              () => err = g.intent('p0', 'azione',
                  {'tipo': tipo, 'bersaglio': cattivo}),
              returnsNormally,
              reason: '$tipo con $cattivo');
          expect(err, isA<String>(), reason: '$tipo con $cattivo');
          expect(err, isNotEmpty, reason: '$tipo con $cattivo');
        }
      }
      // nessun effetto collaterale: monete intatte, nessuna azione aperta
      expect(g.monete['p0'], 7);
      expect(g.sub, 'turn');
      expect(g.azione, isNull);
      expect(g.turn, 'p0');
      // e con il bersaglio giusto l'azione parte ancora
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'}),
          isNull);
      expect(g.sub, 'perdi');
      expect(g.waiting, 'p1');
    });

    test('un giocatore già fuori non può essere preso di mira', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'killer']);
      _monete(g, 'p0', 3);
      _monete(g, 'p1', 1);
      g.mani['p1'] = [];
      g.seat('p1')!.out = true;
      expect(g.intent('p0', 'azione', {'tipo': 'assassinio', 'bersaglio': 'p1'}),
          'Quel giocatore è già fuori');
    });
  });

  group('Coup — sfide', () {
    test('chi sfida un ruolo vero perde un\'influenza e l\'azione prosegue',
        () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['duca', 'contessa']);
      _mano(g, 'p1', ['killer', 'killer']);
      final mazzoPrima = g.deck.length;
      expect(g.intent('p0', 'azione', {'tipo': 'tassa'}), isNull);
      expect(g.sub, 'sfida');
      expect(g.intent('p0', 'sfida'), 'Non tocca a te');
      expect(g.intent('p1', 'sfida'), isNull);
      // p1 ha torto: sceglie la carta da perdere
      expect(g.sub, 'perdi');
      expect(g.waiting, 'p1');
      expect(g.log.last, contains('Gioc0 mostra Duca'));
      expect(g.intent('p1', 'perdi', {'carta': 0}), isNull);
      // la carta mostrata torna nel mazzo e p0 ne pesca una
      expect(_ruoliInMano(g, 'p0').length, 2);
      expect(g.deck.length, mazzoPrima);
      // l'azione va a segno
      expect(g.monete['p0'], 5);
      expect(g.turn, 'p1');
      expect(g.sub, 'turn');
    });

    test('chi sfida un bluff lo fa perdere: azione annullata e niente monete',
        () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['contessa', 'capitano']);
      _mano(g, 'p1', ['killer', 'killer']);
      expect(g.intent('p0', 'azione', {'tipo': 'tassa'}), isNull);
      expect(g.intent('p1', 'sfida'), isNull);
      expect(g.sub, 'perdi');
      expect(g.waiting, 'p0');
      expect(g.log.last, contains('non ha Duca'));
      expect(g.intent('p0', 'perdi', {'carta': 1}), isNull);
      expect(g.monete['p0'], 2);
      expect(_ruoliInMano(g, 'p0'), ['contessa']);
      expect(g.scarti, ['capitano']);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
    });

    test('la carta persa si può indicare con il suo id', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['contessa', 'capitano']);
      g.intent('p0', 'azione', {'tipo': 'tassa'});
      g.intent('p1', 'sfida');
      final carte = g.privateView('p0')['carte'] as List;
      final id = '${carte.first['id']}';
      expect(g.intent('p0', 'perdi', {'carta': id}), isNull);
      expect(g.scarti, ['contessa']);
      expect(g.intent('p0', 'perdi', {'carta': 0}), 'Non c\'è nulla da perdere');
    });

    test('se il bluff è annullato si passa al turno successivo, e il turno '
        'resta di chi ha agito solo finché l\'azione è in corso', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['contessa', 'killer']);
      _mano(g, 'p1', ['killer', 'killer']);
      g.intent('p0', 'azione', {'tipo': 'ruba', 'bersaglio': 'p1'});
      expect(g.intent('p1', 'sfida'), isNull);
      g.intent('p0', 'perdi', {'carta': 0});
      expect(g.monete['p1'], 2);
      expect(g.monete['p0'], 2);
      expect(g.turn, 'p1');
    });

    test('chi passa non torna nella stessa finestra', () {
      final g = _tavolo(4);
      g.deal();
      _mano(g, 'p0', ['duca', 'duca']);
      g.intent('p0', 'azione', {'tipo': 'tassa'});
      expect(g.publicView()['coda'], ['p1', 'p2', 'p3']);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.publicView()['coda'], ['p2', 'p3']);
      expect(g.intent('p1', 'passa'), 'Non tocca a te');
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.intent('p3', 'passa'), isNull);
      expect(g.monete['p0'], 5);
    });
  });

  group('Coup — blocchi', () {
    test('aiuto bloccato dal Duca: nessuno sfida, l\'azione è annullata', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p2', ['duca', 'killer']);
      g.intent('p0', 'azione', {'tipo': 'aiuto'});
      expect(g.sub, 'blocco');
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'blocca', {'ruolo': 'killer'}),
          'Questo ruolo non blocca l\'azione');
      expect(g.intent('p2', 'blocca', {'ruolo': 'duca'}), isNull);
      expect(g.sub, 'sfidaBlocco');
      expect(g.publicView()['blocco']['chi'], 'p2');
      expect(g.intent('p0', 'passa'), isNull);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.monete['p0'], 2);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
    });

    test('blocco sfidato e vero: chi sfida perde un\'influenza, azione annullata',
        () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'killer']);
      _mano(g, 'p2', ['duca', 'contessa']);
      g.intent('p0', 'azione', {'tipo': 'aiuto'});
      g.intent('p1', 'passa');
      g.intent('p2', 'blocca', {'ruolo': 'duca'});
      expect(g.sub, 'sfidaBlocco');
      expect(g.intent('p0', 'sfida'), isNull);
      expect(g.sub, 'perdi');
      expect(g.waiting, 'p0');
      expect(g.intent('p0', 'perdi', {'carta': 0}), isNull);
      expect(g.monete['p0'], 2);
      expect(_ruoliInMano(g, 'p0'), ['killer']);
      // il blocco regge: l'aiuto è annullato
      expect(_ruoliInMano(g, 'p2').length, 2);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
    });

    test('blocco sfidato e falso: chi blocca perde un\'influenza e l\'azione '
        'passa lo stesso', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'killer']);
      _mano(g, 'p2', ['contessa', 'capitano']);
      g.intent('p0', 'azione', {'tipo': 'aiuto'});
      g.intent('p1', 'passa');
      g.intent('p2', 'blocca', {'ruolo': 'duca'});
      expect(g.intent('p0', 'sfida'), isNull);
      expect(g.waiting, 'p2');
      expect(g.intent('p2', 'perdi', {'carta': 0}), isNull);
      expect(_ruoliInMano(g, 'p2'), ['capitano']);
      expect(g.monete['p0'], 4);
      expect(g.sub, 'turn');
      expect(g.turn, 'p1');
    });

    test('un furto si blocca con Capitano o Ambasciatore', () {
      for (final ruolo in ['capitano', 'ambasciatore']) {
        final g = _tavolo(3);
        g.deal();
        _mano(g, 'p0', ['capitano', 'contessa']);
        _mano(g, 'p1', ['contessa', ruolo]);
        g.intent('p0', 'azione', {'tipo': 'ruba', 'bersaglio': 'p1'});
        g.intent('p1', 'passa');
        g.intent('p2', 'passa');
        expect(g.sub, 'blocco');
        expect(g.intent('p1', 'blocca', {'ruolo': ruolo}), isNull,
            reason: 'blocco con $ruolo');
        expect(g.sub, 'sfidaBlocco');
        expect(g.waiting, 'p2');
        expect(g.intent('p2', 'passa'), isNull);
        expect(g.intent('p0', 'passa'), isNull);
        expect(g.monete['p1'], 2, reason: 'blocco con $ruolo');
        expect(g.turn, 'p1');
      }
    });

    test('l\'assassinio si blocca solo con la Contessa', () {
      final g = _tavolo(2);
      g.deal();
      _mano(g, 'p0', ['killer', 'killer']);
      _mano(g, 'p1', ['capitano', 'contessa']);
      _monete(g, 'p0', 3);
      g.intent('p0', 'azione', {'tipo': 'assassinio', 'bersaglio': 'p1'});
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.sub, 'blocco');
      expect(g.intent('p1', 'blocca', {'ruolo': 'capitano'}),
          'Questo ruolo non blocca l\'azione');
      expect(g.intent('p1', 'blocca', {'ruolo': 'contessa'}), isNull);
      expect(g.sub, 'sfidaBlocco');
      expect(g.intent('p0', 'passa'), isNull);
      expect(_ruoliInMano(g, 'p1').length, 2);
      expect(g.sub, 'turn');
    });

    test('il colpo di Stato non si blocca', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'contessa']);
      _mano(g, 'p1', ['duca', 'contessa']);
      _monete(g, 'p0', 7);
      g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'});
      expect(g.sub, 'perdi');
      expect(g.intent('p1', 'blocca', {'ruolo': 'contessa'}),
          'Non è il momento di bloccare');
    });

    test('nessuno può bloccare dopo che la finestra si è chiusa', () {
      final g = _tavolo(3);
      g.deal();
      g.intent('p0', 'azione', {'tipo': 'aiuto'});
      g.intent('p1', 'passa');
      g.intent('p2', 'passa');
      expect(g.intent('p2', 'blocca', {'ruolo': 'duca'}),
          'Non è il momento di bloccare');
      expect(g.monete['p0'], 4);
    });
  });

  group('Coup — influenza e fine partita', () {
    test('perdere l\'ultima carta elimina il giocatore', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'killer']);
      _mano(g, 'p1', ['contessa']);
      _mano(g, 'p2', ['duca', 'duca']);
      _rifornisci(g);
      _monete(g, 'p0', 7);
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'}),
          isNull);
      expect(g.sub, 'perdi');
      expect(g.waiting, 'p1');
      expect(g.intent('p1', 'perdi', {'carta': 0}), isNull);
      expect(g.seat('p1')!.out, isTrue);
      expect(g.phase, PartyPhase.playing);
      expect(g.publicView()['players'][1]['out'], isTrue);
      expect(g.publicView()['players'][1]['cards'], 0);
      // p1 è fuori: si salta e tocca a p2
      expect(g.turn, 'p2');
    });

    test('con due giocatori l\'ultimo rimasto vince subito', () {
      final g = _tavolo(2);
      g.deal();
      _mano(g, 'p0', ['killer', 'contessa']);
      _mano(g, 'p1', ['contessa']);
      _monete(g, 'p0', 7);
      g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'});
      expect(g.sub, 'perdi');
      expect(g.intent('p1', 'perdi', {'carta': 0}), isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.phaseName, 'over');
      expect(g.publicView()['result'], 'p0');
      expect(g.seat('p1')!.out, isTrue);
      expect(g.intent('p0', 'azione', {'tipo': 'reddito'}),
          'La partita è finita');
    });

    test('una partita intera arriva in fondo e il vincitore ha ancora carte',
        () {
      for (final n in [2, 3, 5]) {
        final g = _tavolo(n, seed: 11 + n);
        g.deal();
        _giocaFinoAllaFine(g);
        final v = g.publicView()['result'] as String?;
        expect(v, isNotNull, reason: '$n giocatori');
        final players =
            (g.publicView()['players'] as List).map((e) => (e as Map)).toList();
        final resto =
            players.where((p) => p['id'] != v && (p['cards'] as int) > 0);
        expect(resto, isEmpty, reason: '$n giocatori');
        final vinc = players.firstWhere((p) => p['id'] == v);
        expect(vinc['cards'] as int, greaterThan(0));
        expect(g.sub, 'over');
      }
    });

    test('si continua finché restano due giocatori con carte', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'killer']);
      _mano(g, 'p1', ['contessa']);
      _mano(g, 'p2', ['contessa']);
      _rifornisci(g);
      _monete(g, 'p0', 7);
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'}),
          isNull);
      expect(g.intent('p1', 'perdi', {'carta': 0}), isNull);
      expect(g.phase, PartyPhase.playing);
      expect(g.seat('p1')!.out, isTrue);
      expect(g.turn, 'p2');
      // p2 colpisce p0, che ha ancora due carte: si continua
      _monete(g, 'p2', 7);
      expect(g.intent('p2', 'azione', {'tipo': 'colpo', 'bersaglio': 'p0'}),
          isNull);
      expect(g.sub, 'perdi');
      expect(g.intent('p0', 'perdi', {'carta': 0}), isNull);
      expect(g.phase, PartyPhase.playing);
      expect(_ruoliInMano(g, 'p0').length, 1);
      // p1 è fuori: il turno salta a p0
      expect(g.turn, 'p0');
      // p0 elimina p2 e resta solo al tavolo
      _monete(g, 'p0', 7);
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p2'}),
          isNull);
      expect(g.intent('p2', 'perdi', {'carta': 0}), isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.publicView()['result'], 'p0');
      expect(g.sub, 'over');
    });
  });

  group('Coup — segretezza', () {
    test('le carte coperte degli altri non compaiono nella mia vista', () {
      final g = _tavolo(4);
      g.deal();
      final view = jsonEncode(g.viewFor('p1'));
      // nella vista di p1 ci sono solo le SUE due carte
      expect('"role"'.allMatches(view).length, 2);
      expect(jsonEncode(g.publicView()).contains('"role"'), isFalse);
      // nessun id di carta di un altro giocatore finisce nella mia vista
      for (final altro in ['p0', 'p2', 'p3']) {
        for (final c in g.privateView(altro)['carte'] as List) {
          expect(view.contains('"${c['id']}"'), isFalse,
              reason: 'carta ${c['id']} di $altro');
        }
      }
      // e nemmeno i ruoli
      final miei = _ruoliInMano(g, 'p1');
      final pubblica = jsonEncode(g.publicView());
      for (final altro in ['p0', 'p2', 'p3']) {
        for (final r in _ruoliInMano(g, altro)) {
          if (miei.contains(r)) continue;
          expect(pubblica.contains('"$r"'), isFalse,
              reason: 'ruolo nascosto $r');
        }
      }
    });

    test('il mazzo non è leggibile dalla vista pubblica', () {
      final g = _tavolo(3);
      g.deal();
      final pubblica = jsonEncode(g.publicView());
      for (final c in g.deck) {
        expect(pubblica.contains('"${c.id}"'), isFalse);
      }
      // il conteggio delle carte nel mazzo è pubblico, il contenuto no
      expect(g.publicView()['mazzo'], 15 - 6);
    });

    test('le carte scoperte sono pubbliche', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'killer']);
      _mano(g, 'p1', ['contessa']);
      _monete(g, 'p0', 7);
      g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'});
      g.intent('p1', 'perdi', {'carta': 0});
      expect(g.publicView()['scarti'], ['contessa']);
      expect(g.publicView()['players'][1]['cards'], 0);
    });

    test('la vista pubblica non contiene le carte pescate per lo Scambio', () {
      final g = _tavolo(3);
      g.deal();
      _rifornisci(g);
      g.intent('p0', 'azione', {'tipo': 'scambio'});
      g.intent('p1', 'passa');
      g.intent('p2', 'passa');
      expect(g.sub, 'scambio');
      final pubblica = jsonEncode(g.publicView());
      for (final c in g.pescate) {
        expect(pubblica.contains('"${c.id}"'), isFalse);
      }
      expect(g.privateView('p0')['pescate'], isNotEmpty);
      expect(g.privateView('p2').containsKey('pescate'), isFalse);
    });
  });

  group('Coup — abbandoni', () {
    test('un giocatore che sparisce non blocca la partita', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['duca', 'contessa']);
      _mano(g, 'p1', ['killer', 'killer']);
      _mano(g, 'p2', ['contessa', 'capitano']);
      g.intent('p0', 'azione', {'tipo': 'tassa'});
      expect(g.sub, 'sfida');
      expect(g.waiting, 'p1');
      g.eliminate('p1');
      expect(g.seat('p1')!.out, isTrue);
      expect(g.sub, 'sfida');
      expect(g.waiting, 'p2');
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.monete['p0'], 5);
      expect(g.turn, 'p2');
    });

    test('se sparisce chi è di turno si passa al successivo', () {
      final g = _tavolo(3);
      g.deal();
      g.eliminate('p0');
      expect(g.turn, 'p1');
      expect(g.sub, 'turn');
    });

    test('se spariscono tutti tranne uno, quello vince', () {
      final g = _tavolo(3);
      g.deal();
      g.eliminate('p0');
      g.eliminate('p1');
      expect(g.phase, PartyPhase.over);
      expect(g.publicView()['result'], 'p2');
    });

    test('se sparisce chi sta facendo lo Scambio la partita va avanti', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['ambasciatore', 'contessa']);
      _mano(g, 'p1', ['killer', 'killer']);
      _mano(g, 'p2', ['killer', 'killer']);
      _rifornisci(g);
      expect(g.intent('p0', 'azione', {'tipo': 'scambio'}), isNull);
      expect(g.intent('p1', 'passa'), isNull);
      expect(g.intent('p2', 'passa'), isNull);
      expect(g.sub, 'scambio');
      g.eliminate('p0');
      expect(g.seat('p0')!.out, isTrue);
      expect(g.sub, 'turn');
      expect(g.turn, isNot('p0'));
      expect(g.seat(g.waiting!)!.out, isFalse);
      _giocaFinoAllaFine(g);
    });

    test('se sparisce chi deve perdere un\'influenza la partita va avanti', () {
      final g = _tavolo(3);
      g.deal();
      _mano(g, 'p0', ['killer', 'contessa']);
      _mano(g, 'p1', ['contessa', 'duca']);
      _mano(g, 'p2', ['duca', 'killer']);
      _rifornisci(g);
      _monete(g, 'p0', 7);
      expect(g.intent('p0', 'azione', {'tipo': 'colpo', 'bersaglio': 'p1'}),
          isNull);
      expect(g.sub, 'perdi');
      expect(g.waiting, 'p1');
      g.eliminate('p1');
      expect(g.seat('p1')!.out, isTrue);
      expect(g.sub, 'turn');
      expect(g.turn, isNot('p1'));
      expect(g.seat(g.waiting!)!.out, isFalse);
      _giocaFinoAllaFine(g);
    });
  });
}
