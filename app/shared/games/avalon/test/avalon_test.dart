import 'dart:convert';
import 'dart:math';

import 'package:game_avalon/avalon.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

AvalonGame _tavolo(int n, {int seed = 7}) {
  final g = AvalonGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Il seat che ha quel ruolo (il primo, se il ruolo è ripetuto).
String _chi(AvalonGame g, String ruolo) =>
    g.ruoli.entries.firstWhere((e) => e.value == ruolo).key;

List<String> _tutti(AvalonGame g, String ruolo) => [
      for (final e in g.ruoli.entries)
        if (e.value == ruolo) e.key,
    ];

List<String> _malvagi(AvalonGame g) => [
      for (final e in g.ruoli.entries)
        if (avalonMalvagi.contains(e.value)) e.key,
    ];

/// Il capo propone [squadra].
String? _proponi(AvalonGame g, List<String> squadra) =>
    g.intent(g.capo!, 'proposta', {'squadra': squadra});

/// Tutti votano sì, tranne i seat in [no].
void _vota(AvalonGame g, {Set<String> no = const {}}) {
  for (final s in g.seats.toList()) {
    if (g.sub != 'voto') break;
    g.intent(s.id, 'voto', {'si': !no.contains(s.id)});
  }
}

/// I membri della squadra mandano la scelta: falliscono solo i [traditori].
void _missione(AvalonGame g, {Set<String> traditori = const {}}) {
  final team = (g.squadra ?? const <String>[]).toList();
  for (final id in team) {
    if (g.sub != 'missione') break;
    g.intent(id, 'missione', {'fallisci': traditori.contains(id)});
  }
}

/// Una squadra della taglia giusta che contiene tutti i [dentro] indicati.
List<String> _squadraCon(AvalonGame g, List<String> dentro) {
  final ids = [...dentro];
  for (final s in g.active) {
    if (ids.length >= g.dimensione) break;
    if (!ids.contains(s.id)) ids.add(s.id);
  }
  return ids.take(g.dimensione).toList(growable: false);
}

/// Gioca una missione intera: il capo propone, tutti votano sì, i [traditori]
/// membri della squadra fanno fallire.
void _giocaMissione(AvalonGame g,
    {Set<String> traditori = const {}, List<String>? squadra}) {
  final ids = squadra ??
      g.active.take(g.dimensione).map((s) => s.id).toList(growable: false);
  expect(_proponi(g, ids), isNull);
  _vota(g);
  _missione(g, traditori: traditori);
}

/// Porta la partita fino in fondo giocando sempre mosse legali: tutti votano
/// sì, nessuno fa fallire le missioni, l'Assassino colpisce Merlino.
void _giocaFinoAllaFine(AvalonGame g) {
  var passi = 0;
  while (g.phase == PartyPhase.playing && passi++ < 300) {
    switch (g.sub) {
      case 'proposta':
        final ids =
            g.active.take(g.dimensione).map((s) => s.id).toList(growable: false);
        expect(_proponi(g, ids), isNull);
        break;
      case 'voto':
        _vota(g);
        break;
      case 'missione':
        _missione(g);
        break;
      case 'assassino':
        final a = _chi(g, 'assassino');
        expect(
            g.intent(a, 'assassina', {'bersaglio': _chi(g, 'merlino')}), isNull);
        break;
    }
  }
  expect(g.phase, PartyPhase.over);
  expect(g.sub, 'over');
}

void main() {
  // --------------------------------------------------------------------------
  group('Avalon — assegnazione dei ruoli', () {
    test('i ruoli in gioco dipendono dal numero di giocatori', () {
      expect(AvalonGame.ruoliPer(5).length, 5);
      expect(AvalonGame.ruoliPer(6).length, 6);
      expect(AvalonGame.ruoliPer(7).length, 7);
      expect(AvalonGame.ruoliPer(8).length, 8);
      expect(AvalonGame.ruoliPer(9).length, 9);
      expect(AvalonGame.ruoliPer(10).length, 10);

      Map<String, int> conta(List<String> l) {
        final m = <String, int>{};
        for (final r in l) {
          m[r] = (m[r] ?? 0) + 1;
        }
        return m;
      }

      expect(conta(AvalonGame.ruoliPer(5)),
          {'merlino': 1, 'assassino': 1, 'percival': 1, 'fedele': 2});
      expect(conta(AvalonGame.ruoliPer(6))['morgana'], 1);
      expect(conta(AvalonGame.ruoliPer(6))['fedele'], 2);
      expect(conta(AvalonGame.ruoliPer(6)).containsKey('mordred'), isFalse);
      expect(conta(AvalonGame.ruoliPer(7))['mordred'], 1);
      expect(conta(AvalonGame.ruoliPer(7))['fedele'], 2);
      expect(conta(AvalonGame.ruoliPer(7)).containsKey('oberon'), isFalse);
      expect(conta(AvalonGame.ruoliPer(8))['oberon'], 1);
      expect(conta(AvalonGame.ruoliPer(8))['fedele'], 2);
      expect(conta(AvalonGame.ruoliPer(9))['fedele'], 3);
      expect(conta(AvalonGame.ruoliPer(10))['fedele'], 4);
      // In ogni configurazione c'è sempre un Merlino e un Assassino.
      for (var n = 5; n <= 10; n++) {
        expect(conta(AvalonGame.ruoliPer(n))['merlino'], 1);
        expect(conta(AvalonGame.ruoliPer(n))['assassino'], 1);
        expect(conta(AvalonGame.ruoliPer(n))['percival'], 1);
      }
    });

    test('deal distribuisce i ruoli su tutti i seat', () {
      for (var n = 5; n <= 10; n++) {
        final g = _tavolo(n);
        g.deal();
        expect(g.phase, PartyPhase.playing);
        expect(g.sub, 'proposta');
        expect(g.ruoli.length, n);
        expect(g.seats.every((s) => g.ruoli.containsKey(s.id)), isTrue);
        final atteso = [...AvalonGame.ruoliPer(n)]..sort();
        final dati = g.ruoli.values.toList()..sort();
        expect(dati, atteso);
        // Assassino da solo a 5, poi Morgana, Mordred e Oberon.
        const malvagi = {5: 1, 6: 2, 7: 3, 8: 4, 9: 4, 10: 4};
        expect(_malvagi(g).length, malvagi[n]);
      }
    });

    test('il deal mescola davvero i ruoli (seed diverso, ruoli diversi)', () {
      final a = _tavolo(7, seed: 1)..deal();
      final b = _tavolo(7, seed: 2)..deal();
      final c = _tavolo(7, seed: 3)..deal();
      final chiavi = [a.ruoli.values.join(','), b.ruoli.values.join(','),
        c.ruoli.values.join(',')];
      expect(chiavi.toSet().length, greaterThan(1));
      // Il Merlino non è sempre al primo posto.
      expect(
          [a, b, c].any((g) => g.ruoli['p0'] != 'merlino'), isTrue);
    });

    test('deal è rigiocabile (rivincita)', () {
      final g = _tavolo(6);
      g.deal();
      _proponi(g, ['p0', 'p1']);
      _vota(g, no: {'p0'});
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'proposta');
      expect(g.rifiuti, 0);
      expect(g.missione, 0);
      expect(g.missioni, isEmpty);
      expect(g.voti, isEmpty);
      expect(g.squadra, isNull);
      expect(g.capo, 'p0');
      expect(g.publicView()['result'], isNull);
    });

    test('nessuno può agire prima del deal', () {
      final g = _tavolo(5);
      expect(g.intent('p0', 'proposta', {'squadra': ['p0', 'p1']}),
          'La partita non è ancora iniziata');
      expect(g.intent('p0', 'voto', {'si': true}),
          'La partita non è ancora iniziata');
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — conoscenza privata', () {
    test('Merlino vede i malvagi tranne Mordred', () {
      final g = _tavolo(7);
      g.deal();
      final merlino = _chi(g, 'merlino');
      final vedi = (g.privateView(merlino)['vedi'] as List).cast<String>();
      expect(vedi.toSet(),
          {'assassino', 'morgana'}.map((r) => _chi(g, r)).toSet());
      expect(vedi.contains(_chi(g, 'mordred')), isFalse);
      expect(vedi.contains(merlino), isFalse);
      // Mordred non è visibile, gli altri malvagi sì.
      expect(vedi.length, 2);
    });

    test('con 8 giocatori Merlino vede anche Oberon', () {
      final g = _tavolo(8);
      g.deal();
      final vedi =
          (g.privateView(_chi(g, 'merlino'))['vedi'] as List).cast<String>();
      expect(vedi.contains(_chi(g, 'oberon')), isTrue);
      expect(vedi.contains(_chi(g, 'mordred')), isFalse);
      expect(vedi.length, 3);
    });

    test('Percival vede Merlino e Morgana senza sapere chi è chi', () {
      final g = _tavolo(6);
      g.deal();
      final candidati = (g.privateView(_chi(g, 'percival'))['candidati'] as List)
          .cast<String>();
      expect(candidati.length, 2);
      expect(candidati.toSet(),
          {_chi(g, 'merlino'), _chi(g, 'morgana')});
      // Nessuna informazione su chi dei due sia Merlino.
      final view = g.privateView(_chi(g, 'percival'));
      expect(view.containsKey('vedi'), isFalse);
      expect(view.containsKey('complici'), isFalse);
    });

    test('i malvagi si vedono fra loro, Oberon no', () {
      final g = _tavolo(8);
      g.deal();
      final assassino = _chi(g, 'assassino');
      final morgana = _chi(g, 'morgana');
      final mordred = _chi(g, 'mordred');
      final oberon = _chi(g, 'oberon');

      final vediA =
          (g.privateView(assassino)['complici'] as List).cast<String>();
      expect(vediA.toSet(), {morgana, mordred});
      expect(vediA.contains(oberon), isFalse);

      final vediO =
          (g.privateView(oberon)['complici'] as List).cast<String>();
      expect(vediO, isEmpty);

      // Oberon non compare fra i complici di nessuno.
      for (final m in [assassino, morgana, mordred]) {
        final c = (g.privateView(m)['complici'] as List).cast<String>();
        expect(c.contains(oberon), isFalse);
        expect(c.contains(m), isFalse);
      }
    });

    test('un Fedele non vede nessuno', () {
      final g = _tavolo(6);
      g.deal();
      final fedele = _tutti(g, 'fedele').first;
      final view = g.privateView(fedele);
      expect(view['ruolo'], 'fedele');
      expect(view['nome'], 'Fedele di Artù');
      expect(view.containsKey('vedi'), isFalse);
      expect(view.containsKey('candidati'), isFalse);
      expect(view.containsKey('complici'), isFalse);
    });

    test('ognuno conosce il proprio ruolo', () {
      final g = _tavolo(9);
      g.deal();
      for (final s in g.seats) {
        expect(g.privateView(s.id)['ruolo'], g.ruoli[s.id]);
        expect(g.privateView(s.id)['nome'], avalonNomi[g.ruoli[s.id]]);
      }
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — taglie e proposta', () {
    test('le taglie delle missioni sono quelle della tabella', () {
      expect(AvalonGame.tagliePer(5), [2, 3, 2, 3, 3]);
      expect(AvalonGame.tagliePer(6), [2, 3, 4, 3, 4]);
      expect(AvalonGame.tagliePer(7), [2, 3, 3, 4, 4]);
      expect(AvalonGame.tagliePer(8), [3, 4, 4, 5, 5]);
      expect(AvalonGame.tagliePer(9), [3, 4, 4, 5, 5]);
      expect(AvalonGame.tagliePer(10), [3, 4, 5, 5, 5]);
    });

    test('la taglia della missione in corso segue il deal', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.publicView()['dimensione'], 2);
      expect(g.publicView()['missione'], 1);
      expect((g.publicView()['taglie'] as List).length, 5);
      expect(g.minPlayers, 5);
      expect(g.maxPlayers, 10);
      expect(g.phaseName, 'proposta');
      expect(g.title, contains('Avalon'));
    });

    test('solo il capo propone, e con il numero giusto di giocatori', () {
      final g = _tavolo(5);
      g.deal();
      final capo = g.capo!;
      final altro = g.seats.firstWhere((s) => s.id != capo).id;
      expect(g.intent(altro, 'proposta', {'squadra': [altro, capo]}),
          'Solo il capo può proporre la squadra');
      expect(_proponi(g, [capo]), contains('esattamente 2'));
      expect(_proponi(g, [capo, altro, 'p4']), contains('esattamente 2'));
      expect(_proponi(g, [capo, capo]), 'Giocatore ripetuto nella squadra');
      expect(_proponi(g, [capo, 'nessuno']), 'Giocatore non valido');
      expect(_proponi(g, [capo, altro]), isNull);
      expect(g.sub, 'voto');
      expect(g.squadra, [capo, altro]);
      // Non si propone mentre si vota.
      expect(_proponi(g, [capo, altro]), 'Non è il momento di proporre la squadra');
    });

    test('non si propone fuori dalla fase di proposta', () {
      final g = _tavolo(6);
      g.deal();
      final capo = g.capo!;
      _proponi(g, [capo, 'p5']);
      _vota(g);
      expect(g.sub, 'missione');
      expect(g.intent(capo, 'proposta', {'squadra': [capo, 'p5']}),
          'Non è il momento di proporre la squadra');
    });

    test('una proposta senza lista viene rifiutata', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.intent(g.capo!, 'proposta'), 'Scegli i giocatori della squadra');
      expect(g.intent(g.capo!, 'proposta', {'squadra': 'p0'}), isNotNull);
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — voto sulla proposta', () {
    test('tutti devono votare e i voti sono pubblici', () {
      final g = _tavolo(5);
      g.deal();
      _proponi(g, ['p0', 'p1']);
      expect(g.intent('p9', 'voto', {'si': true}), 'Giocatore non valido');
      expect(g.intent('p0', 'voto', {'si': 'si'}), 'Voto non valido');
      expect(g.intent('p0', 'voto', {'si': true}), isNull);
      expect(g.intent('p0', 'voto', {'si': false}), 'Hai già votato');
      expect(g.sub, 'voto');
      // Il voto di p0 è già visibile a tutti.
      final voti = (g.publicView()['voti'] as Map).cast<String, bool>();
      expect(voti['p0'], true);
      expect(voti.length, 1);
      for (final id in ['p1', 'p2', 'p3', 'p4']) {
        expect(g.intent(id, 'voto', {'si': true}), isNull);
      }
      expect(g.sub, 'missione');
    });

    test('maggioranza stretta: la proposta approvata passa alla missione', () {
      final g = _tavolo(5);
      g.deal();
      _proponi(g, ['p0', 'p1']);
      // 4 sì, 1 no: approvata.
      _vota(g, no: {'p4'});
      expect(g.sub, 'missione');
      expect(g.rifiuti, 0);
      expect(g.publicView()['sub'], 'missione');
      expect(g.phaseName, 'missione');
      expect((g.publicView()['voti'] as Map).length, 5);
    });

    test('proposta rifiutata: il comando passa al prossimo seat', () {
      final g = _tavolo(6);
      g.deal();
      expect(g.capo, 'p0');
      _proponi(g, ['p0', 'p1']);
      // 4 no, 2 sì: rifiutata.
      _vota(g, no: {'p0', 'p2', 'p3', 'p4'});
      expect(g.sub, 'proposta');
      expect(g.rifiuti, 1);
      expect(g.capo, 'p1');
      expect(g.squadra, isNull);
      expect(g.missione, 0);
      // Un secondo rifiuto sposta ancora il comando.
      _proponi(g, ['p1', 'p2']);
      _vota(g, no: {'p0', 'p1', 'p3', 'p4'});
      expect(g.rifiuti, 2);
      expect(g.capo, 'p2');
    });

    test('un pareggio vale come rifiuto', () {
      final g = _tavolo(6);
      g.deal();
      _proponi(g, ['p0', 'p1']);
      // 3 sì, 3 no: pareggio -> rifiutata.
      _vota(g, no: {'p3', 'p4', 'p5'});
      expect(g.sub, 'proposta');
      expect(g.rifiuti, 1);
      expect(g.capo, 'p1');
    });

    test('non si vota senza una proposta', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.intent('p0', 'voto', {'si': true}),
          'Non c\'è una proposta da votare');
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — missione', () {
    test('solo i membri della squadra scelgono', () {
      final g = _tavolo(6);
      g.deal();
      _proponi(g, ['p0', 'p1']);
      _vota(g);
      expect(g.sub, 'missione');
      expect(g.intent('p4', 'missione', {'fallisci': false}),
          'Non fai parte di questa squadra');
      expect(g.intent('p0', 'missione', {'fallisci': 'no'}), 'Scelta non valida');
      expect(g.intent('p0', 'missione', {'fallisci': false}), isNull);
      expect(g.intent('p0', 'missione', {'fallisci': false}), 'Hai già scelto');
    });

    test('un buono non può far fallire la missione', () {
      final g = _tavolo(5);
      g.deal();
      final fedele = _tutti(g, 'fedele').first;
      final altro = g.seats.firstWhere((s) => s.id != fedele).id;
      _proponi(g, [fedele, altro]);
      _vota(g);
      expect(g.intent(fedele, 'missione', {'fallisci': true}),
          'I giocatori buoni non possono far fallire la missione');
      expect(g.votiMissione.containsKey(fedele), isFalse);
      // Con false invece partecipa.
      expect(g.intent(fedele, 'missione', {'fallisci': false}), isNull);
    });

    test('missione riuscita: nessuno fallisce', () {
      final g = _tavolo(5);
      g.deal();
      _proponi(g, ['p0', 'p1']);
      _vota(g);
      _missione(g);
      expect(g.sub, 'proposta');
      expect(g.missione, 1);
      expect(g.rifiuti, 0);
      final risultati = (g.publicView()['risultati'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(risultati.length, 1);
      expect(risultati.first['esito'], 'riuscita');
      expect(risultati.first['squadra'], ['p0', 'p1']);
      expect(g.publicView()['dimensione'], 3);
      expect(g.publicView()['missione'], 2);
      // Il comando passa al prossimo seat.
      expect(g.capo, 'p1');
      expect(g.squadra, isNull);
      expect(g.voti, isEmpty);
      expect(g.votiMissione, isEmpty);
    });

    test('missione fallita: basta un traditore', () {
      final g = _tavolo(6);
      g.deal();
      final traditore = _malvagi(g).first;
      final altro = g.seats.firstWhere((s) => s.id != traditore).id;
      _proponi(g, [traditore, altro]);
      _vota(g);
      _missione(g, traditori: {traditore});
      expect(g.sub, 'proposta');
      final risultati = (g.publicView()['risultati'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(risultati.first['esito'], 'fallita');
      expect(g.missione, 1);
    });

    test('i rifiuti tornano a zero dopo una missione decisa', () {
      final g = _tavolo(5);
      g.deal();
      _proponi(g, ['p0', 'p1']);
      _vota(g, no: {'p2', 'p3', 'p4'});
      expect(g.rifiuti, 1);
      _proponi(g, ['p1', 'p2']);
      _vota(g);
      expect(g.rifiuti, 1); // approvata: il contatore resta finché la
      // missione non viene decisa
      _missione(g);
      expect(g.rifiuti, 0);
    });

    test('le taglie delle 5 missioni si susseguono', () {
      final g = _tavolo(5);
      g.deal();
      final traditore = _malvagi(g).first;
      final viste = <int>[];
      for (var i = 0; i < 5; i++) {
        expect(g.sub, 'proposta');
        viste.add(g.dimensione);
        // Il traditore entra sempre in squadra: fa fallire le prime due
        // missioni, poi lascia vincere i Buoni fino alla quinta.
        final ids = [
          traditore,
          ...g.active.map((s) => s.id).where((id) => id != traditore),
        ].take(g.dimensione).toList();
        expect(_proponi(g, ids), isNull);
        _vota(g);
        _missione(g, traditori: i < 2 ? {traditore} : const {});
      }
      expect(viste, [2, 3, 2, 3, 3]);
      expect(g.missioni.length, 5);
      expect(g.sub, 'assassino');
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — cinque rifiuti di fila', () {
    test('al quinto rifiuto vincono subito i malvagi', () {
      final g = _tavolo(5);
      g.deal();
      for (var i = 1; i <= 5; i++) {
        final capo = g.capo!;
        final ids = g.active
            .where((s) => s.id != capo)
            .take(g.dimensione - 1)
            .map((s) => s.id)
            .toList();
        expect(_proponi(g, [capo, ...ids]), isNull);
        // Tutti votano no.
        _vota(g, no: g.seats.map((s) => s.id).toSet());
        expect(g.rifiuti, i);
        if (i < 5) {
          expect(g.phase, PartyPhase.playing);
          expect(g.sub, 'proposta');
        }
      }
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.missione, 0);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'malvagi');
      expect('${res['motivo']}', contains('rifiutate'));
      expect(g.intent(g.capo ?? 'p0', 'proposta', {'squadra': ['p0', 'p1']}),
          'La partita è finita');
    });

    test('una missione decisa azzera il contatore dei rifiuti', () {
      final g = _tavolo(5);
      g.deal();
      // 4 rifiuti
      for (var i = 0; i < 4; i++) {
        final capo = g.capo!;
        expect(_proponi(g, [capo, g.seats[(i + 1) % 5].id]), isNull);
        _vota(g, no: g.seats.map((s) => s.id).toSet());
      }
      expect(g.rifiuti, 4);
      expect(g.sub, 'proposta');
      // La quinta proposta passa e la missione si gioca.
      final capo = g.capo!;
      expect(capo, 'p4');
      expect(_proponi(g, [capo, 'p0']), isNull);
      _vota(g);
      _missione(g);
      expect(g.rifiuti, 0);
      expect(g.phase, PartyPhase.playing);
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — vittoria', () {
    test('tre missioni fallite: vincono i malvagi', () {
      final g = _tavolo(6);
      g.deal();
      final traditore = _malvagi(g).first;
      for (var i = 0; i < 3; i++) {
        final capo = g.capo!;
        final team = <String>{
          traditore,
          capo,
          ...g.active.map((s) => s.id),
        }.toList().sublist(0, g.dimensione);
        expect(_proponi(g, team), isNull);
        _vota(g);
        _missione(g, traditori: {traditore});
      }
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'malvagi');
      expect('${res['motivo']}', contains('Tre missioni fallite'));
      expect((res['ruoli'] as List).length, 6);
    });

    test('tre missioni riuscite portano alla fase dell\'Assassino', () {
      final g = _tavolo(7);
      g.deal();
      final assassino = _chi(g, 'assassino');
      for (var i = 0; i < 3; i++) {
        final ids = g.active.take(g.dimensione).map((s) => s.id).toList();
        expect(_proponi(g, ids), isNull);
        _vota(g);
        _missione(g);
      }
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'assassino');
      expect(g.phaseName, 'assassino');
      expect(g.publicView()['result'], isNull);
      // Solo l'Assassino può colpire.
      final outro = g.seats.firstWhere((s) => s.id != assassino).id;
      expect(g.intent(outro, 'assassina', {'bersaglio': outro}),
          'Solo l\'Assassino può colpire');
      expect(g.intent(assassino, 'assassina', {'bersaglio': 'nessuno'}),
          'Bersaglio non valido');
      expect(g.intent(assassino, 'assassina'), 'Scegli un bersaglio');
    });

    test('l\'Assassino indovina Merlino: vincono i malvagi', () {
      final g = _tavolo(7);
      g.deal();
      for (var i = 0; i < 3; i++) {
        final ids = g.active.take(g.dimensione).map((s) => s.id).toList();
        expect(_proponi(g, ids), isNull);
        _vota(g);
        _missione(g);
      }
      expect(g.sub, 'assassino');
      expect(g.intent(_chi(g, 'assassino'), 'assassina',
          {'bersaglio': _chi(g, 'merlino')}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'malvagi');
      expect('${res['motivo']}', contains('Merlino'));
      expect(g.publicView()['bersaglio'], _chi(g, 'merlino'));
      expect(g.phaseName, 'over');
    });

    test('l\'Assassino sbaglia il bersaglio: vincono i buoni', () {
      final g = _tavolo(8);
      g.deal();
      for (var i = 0; i < 3; i++) {
        final ids = g.active.take(g.dimensione).map((s) => s.id).toList();
        expect(_proponi(g, ids), isNull);
        _vota(g);
        _missione(g);
      }
      final assassino = _chi(g, 'assassino');
      final fedele = _tutti(g, 'fedele').first;
      expect(g.intent(assassino, 'assassina', {'bersaglio': fedele}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'buoni');
      expect('${res['motivo']}', contains('sbagliato'));
    });

    test('l\'Assassino può colpire anche se stesso (e perdere)', () {
      final g = _tavolo(5);
      g.deal();
      for (var i = 0; i < 3; i++) {
        final ids = g.active.take(g.dimensione).map((s) => s.id).toList();
        expect(_proponi(g, ids), isNull);
        _vota(g);
        _missione(g);
      }
      final assassino = _chi(g, 'assassino');
      expect(g.intent(assassino, 'assassina', {'bersaglio': assassino}), isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.publicView()['result']['vincitore'], 'buoni');
    });

    test('una partita intera arriva fino in fondo', () {
      final g = _tavolo(9);
      g.deal();
      _giocaFinoAllaFine(g);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'malvagi');
      expect('${res['motivo']}', contains('Merlino'));
      expect((res['ruoli'] as List).length, 9);
      for (final r in res['ruoli'] as List) {
        final m = (r as Map).cast<String, dynamic>();
        expect(m['seat'], isNotNull);
        expect(m['nome'], isNotNull);
        expect(m['ruolo'], g.ruoli[m['seat']]);
      }
      // Dopo la fine non si gioca più.
      expect(g.intent('p0', 'voto', {'si': true}), 'La partita è finita');
      expect(g.intent('p0', 'missione', {'fallisci': false}),
          'La partita è finita');
      expect(g.intent('p0', 'assassina', {'bersaglio': 'p1'}),
          'La partita è finita');
    });

    test('anche una partita con 10 giocatori si chiude', () {
      final g = _tavolo(10, seed: 13);
      g.deal();
      _giocaFinoAllaFine(g);
      expect(g.publicView()['result'], isNotNull);
    });

    test('azioni sconosciute non fanno danni', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.intent('p0', 'balla'), 'Azione sconosciuta');
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — regole di dettaglio e seat che spariscono', () {
    test('alla quarta missione con 7+ giocatori serve più di un traditore', () {
      // 7 giocatori, tre malvagi: la quarta missione ha taglia 4.
      final g = _tavolo(7);
      g.deal();
      expect(g.taglie, [2, 3, 3, 4, 4]);
      final malvagi = _malvagi(g);
      expect(malvagi.length, 3);
      // Prime tre missioni: due riuscite e una fallita (mai tre riuscite,
      // altrimenti la partita finirebbe prima della quarta).
      _giocaMissione(g);
      _giocaMissione(g);
      _giocaMissione(g, traditori: {malvagi.first}, squadra: _squadraCon(g, [malvagi.first]));
      expect(g.missione, 3);
      expect(g.missioni.map((m) => m['esito']).toList(),
          ['riuscita', 'riuscita', 'fallita']);
      // Quarta missione con UN solo traditore: la missione riesce.
      final team = _squadraCon(g, [malvagi.first]);
      expect(team.length, 4);
      _giocaMissione(g, traditori: {malvagi.first}, squadra: team);
      expect(g.missioni.last['missione'], 4);
      expect(g.missioni.last['esito'], 'riuscita',
          reason: 'con 7+ giocatori una sola carta fallimento non basta');
    });

    test('alla quarta missione due traditori fanno fallire la missione', () {
      final g = _tavolo(7);
      g.deal();
      final malvagi = _malvagi(g);
      _giocaMissione(g);
      _giocaMissione(g);
      _giocaMissione(g, traditori: {malvagi.first}, squadra: _squadraCon(g, [malvagi.first]));
      expect(g.missione, 3);
      // Quarta missione con DUE traditori: la missione fallisce.
      final team = _squadraCon(g, [malvagi[0], malvagi[1]]);
      expect(team.length, 4);
      _giocaMissione(g, traditori: {malvagi[0], malvagi[1]}, squadra: team);
      expect(g.missioni.last['missione'], 4);
      expect(g.missioni.last['esito'], 'fallita');
      expect(g.phase, PartyPhase.playing);
    });

    test('con 6 giocatori la quarta missione cade con un solo traditore', () {
      final g = _tavolo(6);
      g.deal();
      final malvagi = _malvagi(g);
      _giocaMissione(g);
      _giocaMissione(g);
      _giocaMissione(g, traditori: {malvagi.first}, squadra: _squadraCon(g, [malvagi.first]));
      expect(g.missione, 3);
      expect(g.taglie, [2, 3, 4, 3, 4]);
      _giocaMissione(g, traditori: {malvagi.first}, squadra: _squadraCon(g, [malvagi.first]));
      expect(g.missioni.last['esito'], 'fallita');
    });

    test('il voto si chiude se sparisce un membro della squadra', () {
      final g = _tavolo(6);
      g.deal();
      final capo = g.capo!;
      final squadra = _squadraCon(g, [capo]);
      expect(_proponi(g, squadra), isNull);
      expect(g.sub, 'voto');
      // Tutti votano tranne due seat, che spariscono.
      final restanti = g.active.map((s) => s.id).toList(growable: false);
      for (final id in restanti.take(restanti.length - 2)) {
        expect(g.intent(id, 'voto', {'si': true}), isNull);
      }
      expect(g.sub, 'voto');
      g.eliminate(restanti[restanti.length - 2]);
      expect(g.sub, 'voto');
      g.eliminate(restanti.last);
      expect(g.sub, 'missione');
      expect(g.phase, PartyPhase.playing);
    });

    test('la missione si chiude se sparisce un membro della squadra', () {
      final g = _tavolo(6);
      g.deal();
      final squadra = _squadraCon(g, [g.capo!]);
      expect(_proponi(g, squadra), isNull);
      _vota(g);
      expect(g.sub, 'missione');
      // Un membro sceglie, l'altro sparisce: la missione deve chiudersi.
      final resta = squadra.first;
      final sparisce = squadra[1];
      expect(g.intent(resta, 'missione', {'fallisci': false}), isNull);
      expect(g.sub, 'missione');
      g.eliminate(sparisce);
      expect(g.sub, 'proposta');
      expect(g.missioni.length, 1);
      expect(g.missioni.first['esito'], 'riuscita');
      // Il seat uscito non può più scegliere nulla.
      expect(g.rifiuti, 0);
    });

    test('se sparisce il capo il comando passa a un seat vivo', () {
      final g = _tavolo(6);
      g.deal();
      final capo = g.capo!;
      expect(capo, isNotNull);
      g.eliminate(capo);
      expect(g.capo, isNot(capo));
      expect(g.seat(g.capo!)!.out, isFalse);
      expect(g.intent(g.capo!, 'proposta',
          {'squadra': _squadraCon(g, [g.capo!])}), isNull);
      expect(g.sub, 'voto');
    });

    test('se sparisce l\'Assassino il colpo passa a un altro malvagio', () {
      final g = _tavolo(8);
      g.deal();
      for (var i = 0; i < 3; i++) {
        _giocaMissione(g);
      }
      expect(g.sub, 'assassino');
      final assassino = _chi(g, 'assassino');
      g.eliminate(assassino);
      expect(g.phase, PartyPhase.playing, reason: 'il colpo non è sparito');
      expect(g.sub, 'assassino');
      final altro = _malvagi(g).firstWhere((id) => id != assassino && !g.seat(id)!.out);
      expect(g.intent(assassino, 'assassina', {'bersaglio': _chi(g, 'merlino')}),
          'Non sei più in gioco');
      expect(g.intent(altro, 'assassina', {'bersaglio': _chi(g, 'merlino')}),
          isNull);
      expect(g.phase, PartyPhase.over);
      expect((g.publicView()['result'] as Map)['vincitore'], 'malvagi');
    });

    test('se spariscono tutti i malvagi il colpo finale non si spara', () {
      final g = _tavolo(5);
      g.deal();
      for (var i = 0; i < 3; i++) {
        _giocaMissione(g);
      }
      expect(g.sub, 'assassino');
      // A 5 giocatori c'è un solo malvagio: l'Assassino.
      g.eliminate(_chi(g, 'assassino'));
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect((g.publicView()['result'] as Map)['vincitore'], 'buoni');
    });
  });

  // --------------------------------------------------------------------------
  group('Avalon — segretezza', () {
    test('la vista pubblica non rivela nessun ruolo prima della fine', () {
      final g = _tavolo(8);
      g.deal();
      final pubblica = jsonEncode(g.publicView());
      expect(pubblica.contains('"ruolo"'), isFalse);
      expect(pubblica.contains('"vedi"'), isFalse);
      expect(pubblica.contains('"candidati"'), isFalse);
      expect(pubblica.contains('"complici"'), isFalse);
      expect(g.publicView()['result'], isNull);
      // Nessun ruolo dichiarato nella lista dei giocatori.
      for (final p in g.publicView()['players'] as List) {
        expect((p as Map).containsKey('ruolo'), isFalse);
      }
    });

    test('nella vista di un giocatore c\'è solo il SUO ruolo', () {
      final g = _tavolo(7);
      g.deal();
      for (final s in g.seats) {
        final view = jsonEncode(g.viewFor(s.id));
        expect('"ruolo"'.allMatches(view).length, 1,
            reason: 'un solo ruolo nella vista di ${s.id}');
        expect((g.viewFor(s.id)['me'] as Map)['ruolo'], g.ruoli[s.id]);
      }
    });

    test('la conoscenza di Merlino e Percival non esce dalla loro vista', () {
      final g = _tavolo(8);
      g.deal();
      final merlino = _chi(g, 'merlino');
      final percival = _chi(g, 'percival');
      for (final s in g.seats) {
        if (s.id != merlino) {
          expect(jsonEncode(g.viewFor(s.id)).contains('"vedi"'), isFalse,
              reason: 'vedi non deve arrivare a ${s.id}');
        }
        if (s.id != percival) {
          expect(jsonEncode(g.viewFor(s.id)).contains('"candidati"'), isFalse,
              reason: 'candidati non deve arrivare a ${s.id}');
        }
      }
      // I complici compaiono solo nelle viste dei malvagi.
      for (final s in g.seats) {
        final haComplici =
            (g.viewFor(s.id)['me'] as Map).containsKey('complici');
        expect(haComplici, avalonMalvagi.contains(g.ruoli[s.id]),
            reason: 'complici in ${s.id}');
      }
    });

    test('le scelte individuali della missione non diventano pubbliche', () {
      final g = _tavolo(6);
      g.deal();
      final traditore = _malvagi(g).first;
      final altro = g.seats.firstWhere((s) => s.id != traditore).id;
      _proponi(g, [traditore, altro]);
      _vota(g);
      expect(g.intent(altro, 'missione', {'fallisci': false}), isNull);
      expect(g.intent(traditore, 'missione', {'fallisci': true}), isNull);
      expect(g.sub, 'proposta');
      final pubblica = jsonEncode(g.publicView());
      expect(pubblica.contains('"fallisci"'), isFalse);
      expect(pubblica.contains('votiMissione'), isFalse);
      // Il risultato pubblica solo esito e squadra: non chi ha fallito.
      final r = ((g.publicView()['risultati'] as List).first as Map)
          .cast<String, dynamic>();
      expect(r.keys.toSet(), {'missione', 'esito', 'squadra'});
      expect(r['esito'], 'fallita');
      // Il dettaglio resta nella vista privata di chi ha scelto.
      expect(g.votiMissione.isEmpty, isTrue);
      // Nessuno dei due sa cosa ha scelto l'altro tramite la vista pubblica.
      for (final s in g.seats) {
        expect(jsonEncode(g.viewFor(s.id)).contains('"fallisci"'), isFalse);
      }
    });

    test('la rivelazione finale è completa per tutti', () {
      final g = _tavolo(6);
      g.deal();
      _giocaFinoAllaFine(g);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      final ruoli = (res['ruoli'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(ruoli.length, 6);
      expect(ruoli.map((r) => r['ruolo']).toList()..sort(),
          g.ruoli.values.toList()..sort());
      for (final r in ruoli) {
        expect(r['nome'], g.seat('${r['seat']}')!.name);
      }
      // La stessa rivelazione arriva identica a ogni telefono.
      final a = jsonEncode(g.viewFor('p0')['public']['result']);
      final b = jsonEncode(g.viewFor('p5')['public']['result']);
      expect(a, b);
    });
  });
}
