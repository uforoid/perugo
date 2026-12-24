import 'dart:convert';
import 'dart:math';

import 'package:game_dixit/dixit.dart';
import 'package:game_dixit/rules.dart';
import 'package:game_dixit/tutorial.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

DixitGame _table(int n, {int seed = 7}) {
  final g = DixitGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Forces the hands (test-only scenario setup: the state is a plain machine).
void _mani(DixitGame g, Map<String, List<int>> m) {
  for (final e in m.entries) {
    g.mani[e.key] = List<int>.of(e.value);
  }
}

/// Every one of the 36 cards is somewhere, exactly once.
void _contaCarte(DixitGame g) {
  final tutte = <int>[
    ...g.deck,
    ...g.scarti,
    if (g.sub == kDixitScelta) ...[
      if (g.cartaRacconto != null) g.cartaRacconto!,
      ...g.scelte.values,
    ] else
      ...g.tavolo,
    for (final m in g.mani.values) ...m,
  ];
  expect(tutte.length, kDixitCarte, reason: 'carte in giro: $tutte');
  expect(tutte.toSet().length, kDixitCarte, reason: 'carta duplicata');
}

/// The clue written by the storyteller, then everybody else chooses a card.
void _finoAlVoto(DixitGame g,
    {required int carta, String testo = 'Un indizio', bool primoDellaMano = true}) {
  final narr = g.narratore!;
  expect(g.intent(narr, 'racconto', {'carta': carta, 'testo': testo}), isNull,
      reason: 'il racconto di $narr è stato rifiutato');
  for (final s in g.seats) {
    if (s.id == narr) continue;
    final c = primoDellaMano ? g.mani[s.id]!.first : g.mani[s.id]!.last;
    expect(g.intent(s.id, 'scegli', {'carta': c}), isNull,
        reason: 'la scelta di ${s.id} è stata rifiutata');
  }
  expect(g.sub, kDixitVoto);
}

/// Everybody votes: [giusti] vote the storyteller's card, the others vote the
/// card of another player (never their own).
void _vota(DixitGame g, {bool tuttiGiusti = false}) {
  final narr = g.narratore!;
  for (final s in g.seats) {
    if (s.id == narr) continue;
    final int v;
    if (tuttiGiusti) {
      v = g.cartaRacconto!;
    } else {
      v = g.tavolo.firstWhere((c) => c != g.scelte[s.id]);
    }
    expect(g.intent(s.id, 'voto', {'carta': v}), isNull,
        reason: 'il voto di ${s.id} è stato rifiutato');
  }
  expect(g.sub == kDixitRisultato || g.phase == PartyPhase.over, isTrue,
      reason: 'il round non si è chiuso: ${g.sub}');
}

/// A whole round with the default "everybody wrong" voting.
void _giocaRound(DixitGame g, {bool tuttiGiusti = false}) {
  _finoAlVoto(g, carta: g.mani[g.narratore!]!.first, testo: 'Indizio ${g.round}');
  _vota(g, tuttiGiusti: tuttiGiusti);
}

/// Collects every int inside a JSON-like structure (bools are not ints in Dart).
void _ints(dynamic v, Set<int> out) {
  if (v is int) {
    out.add(v);
  } else if (v is num) {
    out.add(v.toInt());
  } else if (v is List) {
    for (final e in v) {
      _ints(e, out);
    }
  } else if (v is Map) {
    for (final e in v.entries) {
      _ints(e.value, out);
    }
  }
}

/// The public view carries no secret, and every private view carries only that
/// player's own cards (plus the cards already public on the table).
void _expectSegreti(DixitGame g) {
  final pub = g.publicView();
  expect(pub['tavolo'], everyElement(isA<int>()),
      reason: 'il tavolo non deve dire di chi sono le carte');
  expect(pub.containsKey('voti'), isFalse);
  expect(pub.containsKey('scelte'), isFalse);
  expect(pub.containsKey('scelteCarte'), isFalse);
  expect(pub.containsKey('mani'), isFalse);
  expect(pub.containsKey('cartaRacconto'), isFalse);
  if (g.sub != kDixitRisultato && g.sub != 'over') {
    expect(pub['rivelazione'], isNull,
        reason: 'la rivelazione non è pubblica prima del risultato');
  }
  for (final s in g.seats) {
    final me = (g.viewFor(s.id)['me'] as Map).cast<String, dynamic>();
    expect((me['mano'] as List).cast<int>(), g.mani[s.id] ?? const <int>[],
        reason: 'la mano di ${s.id} non corrisponde a quella del server');
    final ammessi = <int>{
      ...(g.mani[s.id] ?? const <int>[]),
      if (me['scelta'] != null) me['scelta'] as int,
      if (me['voto'] != null) me['voto'] as int,
      if (me['cartaRacconto'] != null) me['cartaRacconto'] as int,
      ...((me['carteVotabili'] as List?) ?? const []).cast<int>(),
    };
    final trovati = <int>{};
    _ints(me, trovati);
    expect(trovati.difference(ammessi), isEmpty,
        reason: 'la vista di ${s.id} contiene carte che non sono sue');
    // le carte in mano agli altri non escono nemmeno dalla parte pubblica
    final pubblico = g.viewFor(s.id)['public'] as Map;
    expect(pubblico['tavolo'], everyElement(isA<int>()));
    expect(pubblico.containsKey('mani'), isFalse);
    expect(pubblico.containsKey('scelte'), isFalse);
    expect(pubblico.containsKey('voti'), isFalse);
  }
}

/// The points assigned by the last round, per seat.
Map<String, int> _puntiRound(DixitGame g) =>
    (g.rivelazione!['punti'] as Map).cast<String, int>();

void main() {
  group('Dixit — preparazione', () {
    test('deal() con 3 giocatori: 6 carte a testa e il narratore è p0', () {
      final g = _table(3);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, kDixitRacconto);
      expect(g.phaseName, 'racconto');
      expect(g.round, 1);
      expect(g.narratore, 'p0');
      expect(g.manoSize, 6);
      for (final s in g.seats) {
        expect(g.mani[s.id], hasLength(6));
        expect(s.score, 0);
        expect(s.out, isFalse);
      }
      expect(g.deck, hasLength(18));
      expect(g.scarti, isEmpty);
      expect(g.tavolo, isEmpty);
      expect(g.testo, isEmpty);
      expect(g.rivelazione, isNull);
      expect(g.result, isNull);
      _contaCarte(g);
    });

    test('deal() con 4 giocatori: ancora 6 carte', () {
      final g = _table(4);
      g.deal();
      expect(g.manoSize, 6);
      for (final s in g.seats) {
        expect(g.mani[s.id], hasLength(6));
      }
      expect(g.deck, hasLength(12));
      _contaCarte(g);
    });

    test('deal() con 5 e 6 giocatori: 4 carte a testa', () {
      final g5 = _table(5);
      g5.deal();
      expect(g5.manoSize, 4);
      for (final s in g5.seats) {
        expect(g5.mani[s.id], hasLength(4));
      }
      expect(g5.deck, hasLength(16));
      _contaCarte(g5);

      final g6 = _table(6);
      g6.deal();
      expect(g6.manoSize, 4);
      for (final s in g6.seats) {
        expect(g6.mani[s.id], hasLength(4));
      }
      expect(g6.deck, hasLength(12));
      _contaCarte(g6);
    });

    test('le 36 carte sono tutte diverse e tutte in giro', () {
      final g = _table(4);
      g.deal();
      final viste = <int>{};
      for (final s in g.seats) {
        viste.addAll(g.mani[s.id]!);
      }
      viste.addAll(g.deck);
      expect(viste, hasLength(kDixitCarte));
      expect(viste, containsAll(<int>[0, 35]));
      expect(kDixitCarte, 36);
    });

    test('nessuno può agire prima che la partita inizi', () {
      final g = _table(3);
      expect(g.intent('p0', 'racconto', {'carta': 1, 'testo': 'ciao'}),
          'La partita non è ancora iniziata');
      expect(g.intent('p1', 'scegli', {'carta': 1}),
          'La partita non è ancora iniziata');
      expect(g.intent('p0', 'prossimo'), 'La partita non è ancora iniziata');
    });

    test('deal() è ripetibile: la rivincita azzera tutto', () {
      final g = _table(3);
      g.deal();
      _giocaRound(g);
      expect(g.sub, kDixitRisultato);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.round, 1);
      expect(g.sub, kDixitRacconto);
      expect(g.narratore, 'p0');
      expect(g.tavolo, isEmpty);
      expect(g.scarti, isEmpty);
      expect(g.testo, isEmpty);
      expect(g.rivelazione, isNull);
      expect(g.result, isNull);
      for (final s in g.seats) {
        expect(s.score, 0);
        expect(g.mani[s.id], hasLength(6));
      }
      _contaCarte(g);
    });

    test('si vince a 20 punti', () {
      expect(puntiPerVincere, 20);
      expect(kDixitTestoMax, 80);
    });
  });

  group('Dixit — il racconto', () {
    test('solo il narratore può raccontare', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'racconto', {'carta': g.mani['p1']!.first, 'testo': 'x'}),
          'Non sei il narratore');
      expect(g.sub, kDixitRacconto);
    });

    test('giocatore sconosciuto e azione sconosciuta', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p9', 'racconto', {'carta': 1, 'testo': 'x'}),
          'Giocatore sconosciuto');
      expect(g.intent('p0', 'balla'), 'Azione sconosciuta');
    });

    test('la carta del racconto deve essere in mano', () {
      final g = _table(3);
      g.deal();
      _mani(g, {'p0': [0, 1, 2], 'p1': [3, 4], 'p2': [5, 6]});
      expect(g.intent('p0', 'racconto', {'carta': 9, 'testo': 'blu'}),
          'Non hai questa carta in mano');
      expect(g.intent('p0', 'racconto', {'testo': 'blu'}), 'Carta non valida');
      expect(g.intent('p0', 'racconto', {'carta': 'drago', 'testo': 'blu'}),
          'Carta non valida');
    });

    test('l\'indizio non può essere vuoto', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'racconto', {'carta': g.mani['p0']!.first}),
          'Scrivi un indizio per la tua carta');
      expect(
          g.intent('p0', 'racconto', {'carta': g.mani['p0']!.first, 'testo': '   '}),
          'Scrivi un indizio per la tua carta');
    });

    test('l\'indizio non può superare 80 caratteri', () {
      final g = _table(3);
      g.deal();
      final c = g.mani['p0']!.first;
      expect(
          g.intent('p0', 'racconto', {'carta': c, 'testo': 'a' * 81}),
          'L\'indizio è troppo lungo (massimo 80 caratteri)');
      expect(g.intent('p0', 'racconto', {'carta': c, 'testo': 'a' * 80}), isNull);
      expect(g.testo, hasLength(80));
    });

    test('il racconto passa alla scelta e l\'indizio è pubblico', () {
      final g = _table(3);
      g.deal();
      final carta = g.mani['p0']!.first;
      expect(
          g.intent('p0', 'racconto', {'carta': carta, 'testo': '  Una notte  '}),
          isNull);
      expect(g.sub, kDixitScelta);
      expect(g.testo, 'Una notte');
      expect(g.cartaRacconto, carta);
      expect(g.mani['p0'], isNot(contains(carta)));
      expect(g.mani['p0'], hasLength(5));
      expect(g.publicView()['testo'], 'Una notte');
      expect(g.publicView()['sub'], kDixitScelta);
      expect(g.deveScegliere, {'p1', 'p2'});
      _contaCarte(g);
    });

    test('non si racconta due volte', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'racconto', {'carta': g.mani['p0']!.first, 'testo': 'x'}),
          isNull);
      expect(
          g.intent('p0', 'racconto',
              {'carta': g.mani['p0']!.first, 'testo': 'y'}),
          'Non è il momento del racconto');
    });
  });

  group('Dixit — la scelta', () {
    test('non si sceglie prima del racconto', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'scegli', {'carta': g.mani['p1']!.first}),
          'Non è il momento di scegliere una carta');
    });

    test('il narratore non sceglie altre carte', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p0', 'racconto', {'carta': g.mani['p0']!.first, 'testo': 'x'}),
          isNull);
      expect(g.intent('p0', 'scegli', {'carta': g.mani['p0']!.first}),
          'Il narratore non sceglie altre carte');
    });

    test('ognuno sceglie una volta sola e con una carta che ha', () {
      final g = _table(3);
      g.deal();
      _mani(g, {'p0': [0, 1, 2], 'p1': [3, 4], 'p2': [5, 6]});
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 9}), 'Non hai questa carta in mano');
      expect(g.intent('p1', 'scegli', {}), 'Carta non valida');
      expect(g.intent('p1', 'scegli', {'carta': 3}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 4}), 'Hai già scelto la tua carta');
      expect(g.sub, kDixitScelta);
      expect(g.intent('p9', 'scegli', {'carta': 3}), 'Giocatore sconosciuto');
    });

    test('quando tutti hanno scelto, le carte vanno sul tavolo', () {
      final g = _table(3);
      g.deal();
      _mani(g, {'p0': [0, 1, 2], 'p1': [3, 4], 'p2': [5, 6]});
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 3}), isNull);
      expect(g.sub, kDixitScelta);
      expect(g.tavolo, isEmpty);
      expect(g.intent('p2', 'scegli', {'carta': 5}), isNull);
      expect(g.sub, kDixitVoto);
      expect(g.tavolo, hasLength(3));
      expect(g.tavolo.toSet(), {0, 3, 5});
      expect(g.scelte, {'p1': 3, 'p2': 5});
    });

    test('il tavolo è mescolato: l\'ordine non è quello di gioco', () {
      var diverso = false;
      for (var seed = 1; seed <= 15 && !diverso; seed++) {
        final g = _table(4, seed: seed);
        g.deal();
        _mani(g, {
          'p0': [0, 1],
          'p1': [2, 3],
          'p2': [4, 5],
          'p3': [6, 7],
        });
        expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
        expect(g.intent('p1', 'scegli', {'carta': 2}), isNull);
        expect(g.intent('p2', 'scegli', {'carta': 4}), isNull);
        expect(g.intent('p3', 'scegli', {'carta': 6}), isNull);
        expect(g.tavolo.toSet(), {0, 2, 4, 6});
        if (g.tavolo.join(',') != '0,2,4,6') diverso = true;
      }
      expect(diverso, isTrue, reason: 'il tavolo non viene mai mescolato');
    });

    test('un round intero con il tavolo mescolato, 4 giocatori', () {
      final g = _table(4);
      g.deal();
      final narr = g.narratore!;
      final carta = g.mani[narr]!.first;
      expect(g.intent(narr, 'racconto', {'carta': carta, 'testo': 'Rosso'}), isNull);
      for (final s in g.seats) {
        if (s.id == narr) continue;
        expect(g.intent(s.id, 'scegli', {'carta': g.mani[s.id]!.first}), isNull);
      }
      expect(g.sub, kDixitVoto);
      expect(g.tavolo, hasLength(4));
      expect(g.tavolo, contains(carta));
      for (final c in g.scelte.values) {
        expect(g.tavolo, contains(c));
      }
      _contaCarte(g);
    });
  });

  group('Dixit — il voto', () {
    test('non si vota prima del tavolo', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'voto', {'carta': 1}), 'Non è il momento di votare');
      expect(g.intent('p0', 'racconto', {'carta': g.mani['p0']!.first, 'testo': 'x'}),
          isNull);
      expect(g.intent('p1', 'voto', {'carta': 1}), 'Non è il momento di votare');
    });

    test('il narratore non vota', () {
      final g = _table(3);
      g.deal();
      _finoAlVoto(g, carta: g.mani['p0']!.first);
      expect(g.intent('p0', 'voto', {'carta': g.tavolo.first}),
          'Il narratore non vota');
    });

    test('si vota solo una carta del tavolo', () {
      final g = _table(3);
      g.deal();
      _finoAlVoto(g, carta: g.mani['p0']!.first);
      expect(g.intent('p1', 'voto', {'carta': 35}),
          'Scegli una delle carte sul tavolo');
      final mia = g.scelte['p1']!;
      expect(g.intent('p1', 'voto', {'carta': mia}), 'Non puoi votare la tua carta');
      expect(g.intent('p1', 'voto', {}), 'Carta non valida');
    });

    test('si vota una volta sola', () {
      final g = _table(3);
      g.deal();
      _finoAlVoto(g, carta: g.mani['p0']!.first);
      final scelta = g.tavolo.firstWhere((c) => c != g.scelte['p1']);
      expect(g.intent('p1', 'voto', {'carta': scelta}), isNull);
      expect(g.intent('p1', 'voto', {'carta': scelta}), 'Hai già votato');
      expect(g.sub, kDixitVoto);
      expect(g.publicView()['attesaVoti'], 1);
      expect(g.intent('p9', 'voto', {'carta': scelta}), 'Giocatore sconosciuto');
    });

    test('i voti restano segreti fino al risultato', () {
      final g = _table(4);
      g.deal();
      _finoAlVoto(g, carta: g.mani['p0']!.first);
      final perP1 = g.tavolo.firstWhere((c) => c != g.scelte['p1']);
      final perP2 = g.tavolo.firstWhere((c) => c != g.scelte['p2']);
      expect(g.intent('p1', 'voto', {'carta': perP1}), isNull);
      expect(g.intent('p2', 'voto', {'carta': perP2}), isNull);
      final pub = g.publicView();
      expect(pub['sub'], kDixitVoto);
      expect(pub['votato'], ['p1', 'p2']);
      expect(pub['tavolo'], everyElement(isA<int>()));
      expect(jsonEncode(pub).contains('"voti"'), isFalse);
      expect(pub['rivelazione'], isNull);
      expect(g.privateView('p1')['voto'], perP1);
      expect(g.privateView('p2')['voto'], perP2);
      expect(g.privateView('p3')['voto'], isNull);
      _expectSegreti(g);
    });
  });

  group('Dixit — punteggio', () {
    test('tutti indovinano: narratore 0, gli altri 2, nessun punto da voto', () {
      final g = _table(3);
      g.deal();
      _giocaRound(g, tuttiGiusti: true);
      expect(g.seat('p0')!.score, 0);
      expect(g.seat('p1')!.score, 2);
      expect(g.seat('p2')!.score, 2);
      final riv = g.rivelazione!;
      expect(riv['tipo'], 'tutti');
      expect((riv['punti'] as Map)['p0'], 0);
      expect((riv['punti'] as Map)['p1'], 2);
      expect((riv['punti'] as Map)['p2'], 2);
    });

    test('nessuno indovina: narratore 0, gli altri 2', () {
      final g = _table(4);
      g.deal();
      // Tutti votano la stessa carta sbagliata (quella di p1).
      final narr = g.narratore!;
      final carta = g.mani[narr]!.first;
      expect(g.intent(narr, 'racconto', {'carta': carta, 'testo': 'x'}), isNull);
      for (final s in g.seats) {
        if (s.id == narr) continue;
        expect(g.intent(s.id, 'scegli', {'carta': g.mani[s.id]!.first}), isNull);
      }
      final bersaglio = g.scelte['p1']!;
      for (final s in g.seats) {
        if (s.id == narr || s.id == 'p1') continue;
        expect(g.intent(s.id, 'voto', {'carta': bersaglio}), isNull);
      }
      // p1 non può votare la propria carta: vota quella di p2
      expect(g.intent('p1', 'voto', {'carta': g.scelte['p2']!}), isNull);
      expect(g.sub, kDixitRisultato);
      expect(g.rivelazione!['tipo'], 'nessuno');
      expect(g.seat('p0')!.score, 0);
      expect(g.seat('p1')!.score, 2);
      expect(g.seat('p2')!.score, 2);
      expect(g.seat('p3')!.score, 2);
    });

    test('misto: 3 al narratore, 3 a chi indovina, 1 per ogni voto ricevuto', () {
      final g = _table(4);
      g.deal();
      _mani(g, {
        'p0': [0, 1, 2],
        'p1': [3, 4],
        'p2': [6, 7],
        'p3': [9, 10],
      });
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 3}), isNull);
      expect(g.intent('p2', 'scegli', {'carta': 6}), isNull);
      expect(g.intent('p3', 'scegli', {'carta': 9}), isNull);
      expect(g.sub, kDixitVoto);
      // p1 indovina; p2 e p3 votano la carta di p1 (3) → p1 prende anche 2 voti
      expect(g.intent('p1', 'voto', {'carta': 0}), isNull);
      expect(g.intent('p2', 'voto', {'carta': 3}), isNull);
      expect(g.intent('p3', 'voto', {'carta': 3}), isNull);
      expect(g.sub, kDixitRisultato);
      final riv = g.rivelazione!;
      expect(riv['tipo'], 'misto');
      expect((riv['punti'] as Map)['p0'], 3, reason: 'narratore, senza punti da voto');
      expect((riv['punti'] as Map)['p1'], 5, reason: '3 + 2 voti ricevuti');
      expect((riv['punti'] as Map)['p2'], 0);
      expect((riv['punti'] as Map)['p3'], 0);
      expect(g.seat('p0')!.score, 3);
      expect(g.seat('p1')!.score, 5);
      expect(g.seat('p2')!.score, 0);
      expect(g.seat('p3')!.score, 0);
    });

    test('chi non indovina ma si fa votare prende comunque i suoi punti', () {
      final g = _table(4);
      g.deal();
      _mani(g, {
        'p0': [0, 1],
        'p1': [3, 4],
        'p2': [6, 7],
        'p3': [9, 10],
      });
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 3}), isNull);
      expect(g.intent('p2', 'scegli', {'carta': 6}), isNull);
      expect(g.intent('p3', 'scegli', {'carta': 9}), isNull);
      // p2 indovina; p1 e p3 votano la carta di p2 (6) → p2: 3 + 2
      expect(g.intent('p2', 'voto', {'carta': 0}), isNull);
      expect(g.intent('p1', 'voto', {'carta': 6}), isNull);
      expect(g.intent('p3', 'voto', {'carta': 6}), isNull);
      expect(_puntiRound(g), {'p0': 3, 'p1': 0, 'p2': 5, 'p3': 0});
    });

    test('la rivelazione dice chi ha giocato cosa e chi ha votato cosa', () {
      final g = _table(4);
      g.deal();
      _mani(g, {
        'p0': [0, 1],
        'p1': [3, 4],
        'p2': [6, 7],
        'p3': [9, 10],
      });
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 3}), isNull);
      expect(g.intent('p2', 'scegli', {'carta': 6}), isNull);
      expect(g.intent('p3', 'scegli', {'carta': 9}), isNull);
      expect(g.intent('p1', 'voto', {'carta': 0}), isNull);
      expect(g.intent('p2', 'voto', {'carta': 3}), isNull);
      expect(g.intent('p3', 'voto', {'carta': 3}), isNull);

      final carte = (g.rivelazione!['carte'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(carte, hasLength(4));
      final perCarta = {for (final c in carte) c['carta'] as int: c};
      expect(perCarta[0]!['owner'], 'p0');
      expect(perCarta[0]!['narratore'], isTrue);
      expect(perCarta[0]!['voti'], ['p1']);
      expect(perCarta[3]!['owner'], 'p1');
      expect(perCarta[3]!['narratore'], isFalse);
      expect(perCarta[3]!['voti'], ['p2', 'p3']);
      expect(perCarta[6]!['owner'], 'p2');
      expect(perCarta[6]!['voti'], isEmpty);
      expect(perCarta[9]!['owner'], 'p3');

      final voti = (g.rivelazione!['voti'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(voti, hasLength(3));
      expect(voti.map((v) => v['chi']).toSet(), {'p1', 'p2', 'p3'});
      expect(voti.firstWhere((v) => v['chi'] == 'p1')['giusto'], isTrue);
      expect(voti.firstWhere((v) => v['chi'] == 'p2')['giusto'], isFalse);
      expect(voti.firstWhere((v) => v['chi'] == 'p3')['carta'], 3);

      // e la rivelazione è pubblica
      expect(g.publicView()['rivelazione'], isNotNull);
      expect(g.publicView()['sub'], kDixitRisultato);
      _expectSegreti(g);
    });

    test('ogni voto vale un punto, anche se la carta non era quella vera', () {
      final g = _table(5);
      g.deal();
      _mani(g, {
        'p0': [0, 1],
        'p1': [3, 4],
        'p2': [6, 7],
        'p3': [9, 10],
        'p4': [12, 13],
      });
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 3}), isNull);
      expect(g.intent('p2', 'scegli', {'carta': 6}), isNull);
      expect(g.intent('p3', 'scegli', {'carta': 9}), isNull);
      expect(g.intent('p4', 'scegli', {'carta': 12}), isNull);
      // p1 indovina, gli altri tre votano tutti la carta di p4 (12)
      expect(g.intent('p1', 'voto', {'carta': 0}), isNull);
      expect(g.intent('p2', 'voto', {'carta': 12}), isNull);
      expect(g.intent('p3', 'voto', {'carta': 12}), isNull);
      expect(g.intent('p4', 'voto', {'carta': 12}), 'Non puoi votare la tua carta');
      expect(g.intent('p4', 'voto', {'carta': 3}), isNull);
      // p1: 3 + 1 voto ricevuto (da p4); p4: 2 voti ricevuti (da p2 e p3)
      expect(_puntiRound(g), {'p0': 3, 'p1': 4, 'p2': 0, 'p3': 0, 'p4': 2});
    });
  });

  group('Dixit — fine partita', () {
    test('chi arriva a 20 punti chiude la partita', () {
      final g = _table(4);
      g.deal();
      _mani(g, {
        'p0': [0, 1],
        'p1': [3, 4],
        'p2': [6, 7],
        'p3': [9, 10],
      });
      g.seat('p0')!.score = 17;
      g.seat('p1')!.score = 4;
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'blu'}), isNull);
      expect(g.intent('p1', 'scegli', {'carta': 3}), isNull);
      expect(g.intent('p2', 'scegli', {'carta': 6}), isNull);
      expect(g.intent('p3', 'scegli', {'carta': 9}), isNull);
      expect(g.intent('p1', 'voto', {'carta': 0}), isNull);
      expect(g.intent('p2', 'voto', {'carta': 3}), isNull);
      expect(g.intent('p3', 'voto', {'carta': 3}), isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.phaseName, 'over');
      expect(g.seat('p0')!.score, 20);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'p0');
      expect(res['nome'], 'Gioc0');
      expect(res['punti'], 20);
      final classifica = (res['classifica'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(classifica, hasLength(4));
      expect(classifica.first['seat'], 'p0');
      expect(classifica.first['punti'], 20);
      // p0 17+3; p1 4+3 e 2 voti ricevuti; p2 e p3 fermi
      expect(classifica.map((e) => e['punti']).toList(), [20, 9, 0, 0]);
      expect(g.intent('p0', 'prossimo'), 'La partita è finita');
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'x'}),
          'La partita è finita');
    });

    test('a pari punti vince il primo in ordine di tavolo', () {
      final g = _table(3);
      g.deal();
      g.seat('p1')!.score = 18;
      g.seat('p2')!.score = 18;
      _giocaRound(g, tuttiGiusti: true);
      expect(g.sub, 'over');
      expect(g.seat('p1')!.score, 20);
      expect(g.seat('p2')!.score, 20);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], 'p1');
      final classifica = (res['classifica'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(classifica.map((e) => e['seat']).toList(), ['p1', 'p2', 'p0']);
    });

    test('una partita intera giocata fino in fondo', () {
      final g = _table(4);
      g.deal();
      var giri = 0;
      while (g.phase != PartyPhase.over && giri++ < 40) {
        _giocaRound(g, tuttiGiusti: true);
        if (g.phase == PartyPhase.over) break;
        expect(g.intent('p0', 'prossimo'), isNull);
      }
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], isNotNull);
      expect(res['punti'], greaterThanOrEqualTo(puntiPerVincere));
      expect(g.seat('${res['vincitore']}')!.score, res['punti']);
      expect(giri, greaterThan(1));
      _expectSegreti(g);
    });
  });

  group('Dixit — round successivi e mazzo', () {
    test('prossimo non si può chiedere prima del risultato', () {
      final g = _table(3);
      g.deal();
      expect(g.intent('p1', 'prossimo'), 'Il round non è finito');
      _finoAlVoto(g, carta: g.mani['p0']!.first);
      expect(g.intent('p1', 'prossimo'), 'Il round non è finito');
    });

    test('prossimo apre il round dopo: scarti, mani piene, narratore gira', () {
      final g = _table(3);
      g.deal();
      _giocaRound(g);
      final vecchioTavolo = List<int>.of(g.tavolo);
      expect(vecchioTavolo, hasLength(3));
      expect(g.scarti, isEmpty);
      expect(g.intent('p2', 'prossimo'), isNull);
      expect(g.round, 2);
      expect(g.sub, kDixitRacconto);
      expect(g.narratore, 'p1');
      expect(g.scarti, vecchioTavolo);
      expect(g.tavolo, isEmpty);
      expect(g.testo, isEmpty);
      expect(g.cartaRacconto, isNull);
      expect(g.scelte, isEmpty);
      expect(g.voti, isEmpty);
      expect(g.rivelazione, isNull);
      for (final s in g.seats) {
        expect(g.mani[s.id], hasLength(g.manoSize));
      }
      _contaCarte(g);
    });

    test('il narratore gira in senso orario e torna al primo posto', () {
      final g = _table(3);
      g.deal();
      final turni = <String?>[];
      for (var i = 0; i < 4; i++) {
        turni.add(g.narratore);
        _giocaRound(g);
        expect(g.intent('p0', 'prossimo'), isNull);
      }
      expect(turni, ['p0', 'p1', 'p2', 'p0']);
    });

    test('a mazzo finito gli scarti tornano nel mazzo', () {
      final g = _table(3);
      g.deal();
      // Tutto il mazzo finisce negli scarti: al prossimo round si rimescola.
      g.scarti.addAll(g.deck);
      g.deck.clear();
      expect(g.scarti, hasLength(18));
      _giocaRound(g);
      expect(g.intent('p0', 'prossimo'), isNull);
      // gli scarti (18 carte + le 3 del tavolo) sono tornati nel mazzo
      expect(g.deck, hasLength(18), reason: 'il mazzo è stato riempito dagli scarti');
      expect(g.scarti, isEmpty);
      expect(g.tavolo, isEmpty);
      for (final s in g.seats) {
        expect(g.mani[s.id], hasLength(g.manoSize));
      }
      _contaCarte(g);
    });

    test('molti round di fila: nessuno resta senza carte e non si perde nulla', () {
      final g = _table(3);
      g.deal();
      for (var i = 0; i < 14; i++) {
        expect(g.round, i + 1);
        for (final s in g.seats) {
          expect(g.mani[s.id], hasLength(g.manoSize), reason: 'round ${g.round}');
        }
        _giocaRound(g, tuttiGiusti: true);
        if (g.phase == PartyPhase.over) break;
        expect(g.intent('p0', 'prossimo'), isNull);
        _contaCarte(g);
      }
      _contaCarte(g);
    });
  });

  group('Dixit — segreti e vista', () {
    test('all\'inizio nessuna carta è nel publicView', () {
      final g = _table(4);
      g.deal();
      final pub = jsonEncode(g.publicView());
      for (final s in g.seats) {
        for (final c in g.mani[s.id]!) {
          expect(pub.contains('"$c"'), isFalse,
              reason: 'la carta $c di ${s.id} è nel publicView');
        }
      }
      expect(g.publicView()['tavolo'], isEmpty);
      _expectSegreti(g);
    });

    test('la mano è solo nel privateView del proprietario', () {
      final g = _table(4);
      g.deal();
      for (final s in g.seats) {
        final me = g.privateView(s.id);
        expect((me['mano'] as List).cast<int>(), g.mani[s.id]);
        expect(me['sonoNarratore'], s.id == 'p0');
        expect(me['puoiRaccontare'], s.id == 'p0');
        expect(me['puoiScegliere'], isFalse);
      }
      final players = g.publicView()['players'] as List;
      for (final p in players) {
        final m = (p as Map).cast<String, dynamic>();
        expect(m.containsKey('mano'), isFalse);
        expect(m.containsKey('carta'), isFalse);
        expect(m['handCount'], g.manoSize);
        expect(m['narratore'], m['id'] == 'p0');
      }
      _expectSegreti(g);
    });

    test('durante scelta e voto nessuno vede le carte altrui', () {
      final g = _table(4);
      g.deal();
      _expectSegreti(g);
      final narr = g.narratore!;
      final cartaNarratore = g.mani[narr]!.first;
      expect(g.intent(narr, 'racconto', {'carta': cartaNarratore, 'testo': 'blu'}),
          isNull);
      // la carta del narratore non è pubblica finché il tavolo non esiste
      expect(g.publicView()['tavolo'], isEmpty);
      _expectSegreti(g);
      expect(g.privateView('p1')['puoiScegliere'], isTrue);
      expect(g.privateView('p1')['cartaRacconto'], isNull);
      expect(g.privateView(narr)['cartaRacconto'], cartaNarratore);

      for (final s in g.seats) {
        if (s.id == narr) continue;
        expect(g.intent(s.id, 'scegli', {'carta': g.mani[s.id]!.first}), isNull);
        _expectSegreti(g);
      }
      // ora il tavolo è pubblico ma senza proprietari
      final pub = g.publicView();
      expect(pub['sub'], kDixitVoto);
      expect(pub['tavolo'], everyElement(isA<int>()));
      expect(jsonEncode(pub).contains('"owner"'), isFalse);
      expect(pub['rivelazione'], isNull);
      _expectSegreti(g);

      // e durante il voto nessuno vede i voti altrui
      final scelta = g.tavolo.firstWhere((c) => c != g.scelte['p1']);
      expect(g.intent('p1', 'voto', {'carta': scelta}), isNull);
      expect(g.privateView('p1')['voto'], scelta);
      expect(g.privateView('p2')['voto'], isNull);
      expect(g.publicView()['votato'], ['p1']);
      _expectSegreti(g);
    });

    test('dopo la rivelazione tutto diventa pubblico', () {
      final g = _table(3);
      g.deal();
      _giocaRound(g);
      expect(jsonEncode(g.publicView()).contains('"owner"'), isTrue);
      expect(g.publicView()['rivelazione'], isNotNull);
      _expectSegreti(g);
    });
  });

  group('Dixit — testi', () {
    test('il tutorial è in italiano e descrive le fasi', () {
      expect(dixitRules, startsWith('# Dixit'));
      expect(dixitRules, contains('## Come si gioca'));
      expect(dixitRules, contains('## Consigli'));
      expect(dixitRules, contains('20 punti'));
      expect(dixitRules, contains('80 caratteri'));
      expect(dixitRules.toLowerCase(), contains('narratore'));
      expect(dixitRules.toLowerCase(), contains('vota'));
      expect(dixitTutorial.steps, hasLength(7));
      expect(dixitTutorial.tips, hasLength(3));
      expect(dixitTutorial.duration, '20–40 min');
      expect(dixitTutorial.difficulty, 'Facile');
      expect(dixitTutorial.fact, isNotEmpty);
    });
  });

  group('Dixit — posti abbandonati e input ostili', () {
    test('un posto eliminato in scelta non blocca più il round', () {
      final g = _table(3);
      g.deal();
      expect(g.narratore, 'p0');
      expect(
          g.intent('p0', 'racconto',
              {'carta': g.mani['p0']!.first, 'testo': 'blu'}),
          isNull);
      expect(g.sub, kDixitScelta);
      expect(g.intent('p1', 'scegli', {'carta': g.mani['p1']!.first}), isNull);
      expect(g.publicView()['attesaScelte'], 1);
      // p2 perde la connessione e la grazia scade: il round non lo aspetta più.
      g.eliminate('p2');
      expect(g.sub, kDixitVoto, reason: 'il tavolo si apre senza p2');
      expect(g.publicView()['attesaScelte'], 0);
      expect(g.tavolo.length, 2);
      expect(g.publicView()['attesaVoti'], 1);
      // Un posto eliminato non vota: il round si chiude con il voto di p1.
      expect(g.intent('p2', 'voto', {'carta': g.tavolo.first}),
          'Sei fuori dalla partita');
      final voto = g.tavolo.firstWhere((c) => c != g.scelte['p1']);
      expect(g.intent('p1', 'voto', {'carta': voto}), isNull);
      expect(g.sub, kDixitRisultato);
    });

    test('un posto eliminato in voto chiude il round', () {
      final g = _table(3);
      g.deal();
      expect(
          g.intent('p0', 'racconto',
              {'carta': g.mani['p0']!.first, 'testo': 'rosso'}),
          isNull);
      expect(g.intent('p1', 'scegli', {'carta': g.mani['p1']!.first}), isNull);
      expect(g.intent('p2', 'scegli', {'carta': g.mani['p2']!.first}), isNull);
      expect(g.sub, kDixitVoto);
      final voto = g.tavolo.firstWhere((c) => c != g.scelte['p1']);
      expect(g.intent('p1', 'voto', {'carta': voto}), isNull);
      expect(g.publicView()['attesaVoti'], 1);
      g.eliminate('p2');
      expect(g.sub, kDixitRisultato);
      expect(g.privateView('p2')['puoiVotare'], isFalse);
      expect(g.privateView('p1')['puoiVotare'], isFalse);
    });

    test('un narratore eliminato passa la storia a un posto vivo', () {
      final g = _table(3);
      g.deal();
      expect(g.narratore, 'p0');
      g.eliminate('p0');
      expect(g.narratore, 'p1');
      expect(g.sub, kDixitRacconto);
      expect(g.intent('p0', 'racconto', {'carta': 0, 'testo': 'x'}),
          'Sei fuori dalla partita');
      expect(
          g.intent('p1', 'racconto',
              {'carta': g.mani['p1']!.first, 'testo': 'verde'}),
          isNull);
      expect(g.sub, kDixitScelta);
      // Il tavolo aspetta solo p2.
      expect(g.publicView()['attesaScelte'], 1);
    });

    test('prossimo richiede un posto al tavolo', () {
      final g = _table(3);
      g.deal();
      _giocaRound(g);
      expect(g.sub, kDixitRisultato);
      final round = g.round;
      expect(g.intent('p9', 'prossimo'), 'Giocatore sconosciuto');
      expect(g.intent('', 'prossimo'), 'Giocatore sconosciuto');
      expect(g.round, round);
      expect(g.sub, kDixitRisultato);
      expect(g.intent('p1', 'prossimo'), isNull);
      expect(g.round, round + 1);
    });

    test('una carta non finita o non intera non fa esplodere intent', () {
      final g = _table(3);
      g.deal();
      _mani(g, {
        'p0': [0, 1, 2],
        'p1': [3, 4],
        'p2': [5, 6]
      });
      for (final cattiva in <dynamic>[
        double.infinity,
        double.negativeInfinity,
        double.nan,
        2.7,
        'inf',
      ]) {
        expect(
            g.intent('p0', 'racconto', {'carta': cattiva, 'testo': 'blu'}),
            'Carta non valida',
            reason: 'carta $cattiva');
      }
      expect(g.sub, kDixitRacconto);
      // Un double intero resta una carta valida (arriva così dal JSON).
      expect(
          g.intent('p0', 'racconto', {'carta': 2.0, 'testo': 'blu'}), isNull);
      expect(g.sub, kDixitScelta);
      for (final cattiva in <dynamic>[
        double.infinity,
        double.nan,
        2.7,
      ]) {
        expect(g.intent('p1', 'scegli', {'carta': cattiva}), 'Carta non valida',
            reason: 'carta $cattiva');
      }
      expect(g.scelte, isEmpty);
    });

    test('un posto eliminato non può raccontare, scegliere o votare', () {
      final g = _table(3);
      g.deal();
      g.eliminate('p2');
      expect(g.intent('p2', 'racconto', {'carta': 5, 'testo': 'x'}),
          'Sei fuori dalla partita');
      expect(g.intent('p2', 'scegli', {'carta': 5}),
          'Sei fuori dalla partita');
      expect(g.intent('p2', 'voto', {'carta': 5}), 'Sei fuori dalla partita');
      expect(g.intent('p2', 'balla'), 'Sei fuori dalla partita');
      // Le comprehension non aspettano più quel posto.
      expect(
          g.intent('p0', 'racconto',
              {'carta': g.mani['p0']!.first, 'testo': 'blu'}),
          isNull);
      expect(g.deveScegliere.contains('p2'), isFalse);
    });
  });
}
