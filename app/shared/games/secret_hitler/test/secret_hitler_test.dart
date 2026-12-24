import 'dart:convert';
import 'dart:math';

import 'package:game_secret_hitler/secret_hitler.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

SecretHitlerGame _tavolo(int n) {
  final g = SecretHitlerGame(seats: [], rng: Random(11));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

String _chi(SecretHitlerGame g, String ruolo) =>
    g.seats.firstWhere((s) => g.ruoli[s.id] == ruolo).id;

List<String> _lista(dynamic v) =>
    ((v as List?) ?? const []).map((e) => '$e').toList(growable: false);

/// Mette in cima al mazzo le politiche indicate, in ordine di pesca.
void _mazzo(SecretHitlerGame g, List<String> cima) {
  g.deck.removeRange(0, cima.length);
  g.deck.insertAll(0, cima);
}

/// Riempie i contatori come se fossero già state promulgate [liberali] e
/// [fascisti] politiche: comodo per arrivare subito ai poteri e alle vittorie.
void _quasi(SecretHitlerGame g, {int liberali = 0, int fascisti = 0}) {
  g.liberali = liberali;
  g.fascisti = fascisti;
  for (var i = 0; i < liberali; i++) {
    g.politiche.add('liberale');
  }
  for (var i = 0; i < fascisti; i++) {
    g.politiche.add('fascista');
  }
}

/// Il Presidente candida [chi], oppure il primo candidato legale.
void _nomina(SecretHitlerGame g, {String? chi}) {
  expect(g.sub, 'elezione', reason: 'si candida solo in fase di elezione');
  final tgt = chi ?? g.candidatiLegali().first;
  expect(g.intent(g.presidente!, 'candidato', {'bersaglio': tgt}), isNull);
}

/// Tutti votano [si], tranne quelli in [contro] che votano l'opposto.
void _vota(SecretHitlerGame g,
    {bool si = true, Set<String> contro = const {}}) {
  for (final id in g.active.map((s) => s.id).toList()) {
    g.intent(id, 'voto', {'si': contro.contains(id) ? !si : si});
  }
}

/// Governo completo: candidatura, voto, scarto e promulgazione.
void _governo(SecretHitlerGame g,
    {String? scarta, String? promulga, bool approva = true}) {
  _nomina(g);
  _vota(g, si: approva);
  if (g.sub == 'legislativa') {
    final mano = g.manoPresidente.toList();
    expect(g.intent(g.presidente!, 'scarta', {'politica': scarta ?? mano.first}),
        isNull);
  }
  if (g.sub == 'legislativa2') {
    final mano = g.manoCancelliere.toList();
    expect(
        g.intent(g.cancelliere!, 'promulga', {'politica': promulga ?? mano.first}),
        isNull);
  }
}

void main() {
  // --------------------------------------------------------------------------
  group('Secret Hitler — preparazione', () {
    test('nessuno può agire prima dell\'inizio', () {
      final g = _tavolo(5);
      expect(g.intent('p0', 'candidato', {'bersaglio': 'p1'}),
          'La partita non è ancora iniziata');
      expect(g.intent('p0', 'voto', {'si': true}),
          'La partita non è ancora iniziata');
    });

    test('deal prepara mazzo, contatori e presidenza', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'elezione');
      expect(g.phaseName, 'elezione');
      expect(g.presidente, 'p0');
      expect(g.presidentePrecedente, isNull);
      expect(g.cancelliere, isNull);
      expect(g.cancellierePrecedente, isNull);
      expect(g.liberali, 0);
      expect(g.fascisti, 0);
      expect(g.elezioniFallite, 0);
      expect(g.deck.length, 17);
      expect(g.deck.where((p) => p == 'fascista').length, 11);
      expect(g.deck.where((p) => p == 'liberale').length, 6);
      expect(g.scarti, isEmpty);
      expect(g.politiche, isEmpty);
      expect(g.potere, isNull);
      for (final s in g.seats) {
        expect(s.out, isFalse);
      }
    });

    test('un ruolo per giocatore, ruoli rimescolati nel deal', () {
      final g = _tavolo(7);
      g.deal();
      expect(g.ruoli.length, 7);
      expect(g.ruoli.values.where((r) => r == 'hitler').length, 1);
      for (final s in g.seats) {
        expect(g.ruoli.containsKey(s.id), isTrue);
      }
      // Un secondo deal cambia i ruoli.
      final primo = Map<String, String>.from(g.ruoli);
      var cambiati = false;
      for (var i = 0; i < 6 && !cambiati; i++) {
        g.deal();
        if (jsonEncode(g.ruoli) != jsonEncode(primo)) cambiati = true;
      }
      expect(cambiati, isTrue, reason: 'i ruoli vengono rimescolati');
    });

    test('ruoli assegnati secondo il numero di giocatori', () {
      const attesi = <int, List<int>>{
        // giocatori: [fascisti, hitler, liberali]
        5: [1, 1, 3],
        6: [1, 1, 4],
        7: [2, 1, 4],
        8: [2, 1, 5],
        9: [3, 1, 5],
        10: [3, 1, 6],
      };
      attesi.forEach((n, conta) {
        final g = _tavolo(n);
        g.deal();
        final valori = g.ruoli.values.toList();
        expect(valori.length, n, reason: '$n giocatori');
        expect(valori.where((r) => r == 'fascista').length, conta[0],
            reason: 'fascisti con $n giocatori');
        expect(valori.where((r) => r == 'hitler').length, conta[1],
            reason: 'hitler con $n giocatori');
        expect(valori.where((r) => r == 'liberale').length, conta[2],
            reason: 'liberali con $n giocatori');
        expect(SecretHitlerGame.ruoliPer(n).length, n);
      });
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — conoscenza dei ruoli', () {
    test('i Fascisti vedono i compagni e Hitler', () {
      final g = _tavolo(9);
      g.deal();
      final fascisti = g.seats
          .where((s) => g.ruoli[s.id] == 'fascista')
          .map((s) => s.id)
          .toList();
      expect(fascisti.length, 3);
      final hitler = _chi(g, 'hitler');
      for (final f in fascisti) {
        final conosci = _lista(g.privateView(f)['conosci']);
        expect(conosci, contains(hitler), reason: 'il fascista $f vede Hitler');
        for (final altro in fascisti) {
          if (altro != f) expect(conosci, contains(altro));
        }
        for (final s in g.seats) {
          if (g.ruoli[s.id] == 'liberale') {
            expect(conosci, isNot(contains(s.id)));
          }
        }
      }
    });

    test('Hitler conosce i Fascisti solo con 5 o 6 giocatori', () {
      final g6 = _tavolo(6);
      g6.deal();
      final h6 = _chi(g6, 'hitler');
      final f6 = _chi(g6, 'fascista');
      expect(_lista(g6.privateView(h6)['conosci']), [f6]);

      final g5 = _tavolo(5);
      g5.deal();
      expect(_lista(g5.privateView(_chi(g5, 'hitler'))['conosci']),
          [_chi(g5, 'fascista')]);

      final g7 = _tavolo(7);
      g7.deal();
      expect(_lista(g7.privateView(_chi(g7, 'hitler'))['conosci']), isEmpty);
      expect(g7.ruoli.values.where((r) => r == 'fascista').length, 2);
    });

    test('i Liberali non conoscono nessuno', () {
      final g = _tavolo(8);
      g.deal();
      for (final s in g.seats) {
        if (g.ruoli[s.id] != 'liberale') continue;
        expect(_lista(g.privateView(s.id)['conosci']), isEmpty);
      }
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — elezione del Cancelliere', () {
    test('il Presidente candida e si passa al voto', () {
      final g = _tavolo(6);
      g.deal();
      final tgt = g.candidatiLegali().first;
      expect(g.intent('p0', 'candidato', {'bersaglio': tgt}), isNull);
      expect(g.sub, 'voto');
      expect(g.cancelliere, tgt);
      expect(g.publicView()['cancelliere'], tgt);
      expect(g.privateView('p0').containsKey('mano'), isFalse);
    });

    test('solo il Presidente candida, e non se stesso', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.intent('p1', 'candidato', {'bersaglio': 'p2'}),
          'Solo il Presidente candida il Cancelliere');
      expect(g.intent('p0', 'candidato', {'bersaglio': 'p0'}),
          'Non puoi candidare te stesso');
      expect(g.intent('p0', 'candidato', {'bersaglio': 'nessuno'}),
          'Bersaglio non valido');
      expect(g.intent('p0', 'candidato', {}), 'Scegli un candidato');
    });

    test('il Cancelliere del governo precedente non è candidabile', () {
      final g = _tavolo(5);
      g.deal();
      // p0 candida p2: dopo il governo la presidenza va a p1, che non potrà
      // ricandidare p2.
      _nomina(g, chi: 'p2');
      _vota(g);
      if (g.sub == 'legislativa') {
        expect(g.intent('p0', 'scarta', {'politica': g.manoPresidente.first}),
            isNull);
      }
      if (g.sub == 'legislativa2') {
        expect(g.intent('p2', 'promulga', {'politica': g.manoCancelliere.first}),
            isNull);
      }
      expect(g.cancellierePrecedente, 'p2');
      expect(g.presidente, 'p1');
      expect(g.presidentePrecedente, 'p0');
      expect(g.intent('p1', 'candidato', {'bersaglio': 'p2'}),
          'Non puoi candidare chi è stato appena eletto Cancelliere');
      expect(g.sub, 'elezione');
      expect(g.candidatiLegali(), isNot(contains('p2')));
    });

    test('con più di 5 giocatori nemmeno il Presidente precedente', () {
      final g = _tavolo(7);
      g.deal();
      _governo(g);
      final exPres = g.presidentePrecedente!;
      expect(g.presidente, isNot(exPres));
      expect(g.intent(g.presidente!, 'candidato', {'bersaglio': exPres}),
          'Non puoi candidare chi è stato appena eletto Presidente');
      expect(g.candidatiLegali(), isNot(contains(exPres)));
    });

    test('con 5 giocatori il Presidente precedente è candidabile', () {
      final g = _tavolo(5);
      g.deal();
      _governo(g);
      final exPres = g.presidentePrecedente!;
      expect(g.candidatiLegali(), contains(exPres));
      expect(g.intent(g.presidente!, 'candidato', {'bersaglio': exPres}),
          isNull);
      expect(g.cancelliere, exPres);
    });

    test('un giocatore fuori gioco non è candidabile', () {
      final g = _tavolo(6);
      g.deal();
      g.seat('p3')!.out = true;
      expect(g.intent('p0', 'candidato', {'bersaglio': 'p3'}),
          'Gioc3 non è più in gioco');
      expect(g.candidatiLegali(), isNot(contains('p3')));
    });

    test('dopo il voto non si candida più', () {
      final g = _tavolo(5);
      g.deal();
      _nomina(g);
      expect(g.intent(g.presidente!, 'candidato', {'bersaglio': 'p1'}),
          'Non è il momento di candidare il Cancelliere');
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — voto', () {
    test('maggioranza stretta approva il governo', () {
      final g = _tavolo(5);
      g.deal();
      _nomina(g);
      expect(g.publicView()['voti'], isEmpty);
      _vota(g);
      expect(g.sub, 'legislativa');
      expect(g.elezioniFallite, 0);
      expect(g.manoPresidente.length, 3);
      // I voti sono pubblici, come nel gioco vero.
      final voti = (g.publicView()['voti'] as Map).cast<String, dynamic>();
      expect(voti.length, 5);
      expect(voti['p4'], isTrue);
    });

    test('un pareggio respinge il governo', () {
      final g = _tavolo(6);
      g.deal();
      _nomina(g);
      _vota(g, si: true, contro: {'p0', 'p1', 'p2'});
      expect(g.sub, 'elezione');
      expect(g.cancelliere, isNull);
      expect(g.elezioniFallite, 1);
      expect(g.presidente, 'p1');
      expect(g.manoPresidente, isEmpty);
    });

    test('voti non validi, doppi e fuori fase sono rifiutati', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.intent('p0', 'voto', {'si': true}), 'Non c\'è un voto in corso');
      _nomina(g);
      expect(g.intent('p0', 'voto', {'si': 'boh'}), 'Voto non valido');
      expect(g.intent('p0', 'voto', {'si': true}), isNull);
      expect(g.intent('p0', 'voto', {'si': false}), 'Hai già votato');
      expect(g.intent('nessuno', 'voto', {'si': true}), 'Giocatore non valido');
    });

    test('una candidatura respinta fa girare la presidenza', () {
      final g = _tavolo(5);
      g.deal();
      _nomina(g);
      _vota(g, si: false);
      expect(g.sub, 'elezione');
      expect(g.presidente, 'p1');
      expect(g.presidentePrecedente, 'p0');
      expect(g.voti, isEmpty);
      expect(g.cancellierePrecedente, isNull,
          reason: 'nessun governo eletto: il limite resta quello di prima');
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — elezioni fallite', () {
    test('tre elezioni fallite promulgano la politica in cima, senza potere',
        () {
      final g = _tavolo(5);
      g.deal();
      _quasi(g, fascisti: 2);
      _mazzo(g, ['fascista', 'liberale', 'liberale']);
      for (var i = 0; i < 3; i++) {
        _nomina(g);
        _vota(g, si: false);
        expect(g.elezioniFallite, i == 2 ? 0 : i + 1);
      }
      expect(g.fascisti, 3, reason: 'la terza fascista arriva dal caos');
      expect(g.potere, isNull, reason: 'nessun potere dal caos');
      expect(g.sub, 'elezione');
      expect(g.presidente, 'p3', reason: 'la presidenza gira a ogni tentativo');
      expect(g.politiche.length, 3);
      expect(g.cancelliere, isNull);
      expect(g.log.any((l) => l.contains('Tre governi falliti')), isTrue);
    });

    test('il caos può chiudere la partita', () {
      final g = _tavolo(5);
      g.deal();
      _quasi(g, fascisti: 5);
      _mazzo(g, ['fascista', 'liberale', 'liberale']);
      for (var i = 0; i < 3; i++) {
        _nomina(g);
        _vota(g, si: false);
      }
      expect(g.phase, PartyPhase.over);
      expect(g.publicView()['result']['vincitore'], 'fascisti');
      expect(g.fascisti, 6);
    });

    test('un governo eletto azzera il contatore dei fallimenti', () {
      final g = _tavolo(5);
      g.deal();
      _nomina(g);
      _vota(g, si: false);
      expect(g.elezioniFallite, 1);
      _governo(g); // governo eletto
      expect(g.elezioniFallite, 0);
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — sessione legislativa', () {
    test('una sessione completa: 3 al Presidente, 2 al Cancelliere, 1 in tavola',
        () {
      final g = _tavolo(6);
      g.deal();
      _mazzo(g, ['fascista', 'liberale', 'liberale']);
      _nomina(g);
      _vota(g);
      expect(g.sub, 'legislativa');
      final pres = g.presidente!;
      expect(g.manoPresidente, ['fascista', 'liberale', 'liberale']);
      expect(g.manoCancelliere, isEmpty);

      // Solo il Presidente scarta.
      final canc = g.cancelliere!;
      expect(g.intent(canc, 'scarta', {'politica': 'fascista'}),
          'Solo il Presidente scarta una politica');
      expect(g.intent('p9', 'scarta', {'politica': 'fascista'}),
          'Solo il Presidente scarta una politica');
      expect(g.intent(pres, 'scarta', {'politica': 'fascista'}), isNull);
      expect(g.sub, 'legislativa2');
      expect(g.manoPresidente, isEmpty);
      expect(g.manoCancelliere, ['liberale', 'liberale']);
      expect(g.scarti, ['fascista']);

      // Solo il Cancelliere promulga.
      expect(g.intent(pres, 'promulga', {'politica': 'liberale'}),
          'Solo il Cancelliere promulga una politica');
      expect(g.intent(canc, 'promulga', {'politica': 'fascista'}),
          'Non hai quella politica in mano');
      expect(g.intent(canc, 'promulga', {'politica': 'liberale'}), isNull);

      expect(g.liberali, 1);
      expect(g.fascisti, 0);
      expect(g.politiche, ['liberale']);
      expect(g.scarti, ['fascista', 'liberale'],
          reason: 'la politica non promulgata va negli scarti');
      expect(g.manoCancelliere, isEmpty);
      expect(g.sub, 'elezione');
      expect(g.presidente, 'p1');
      expect(g.cancellierePrecedente, canc);
      expect(g.cancelliere, isNull);
    });

    test('le politiche si possono indicare per posizione', () {
      final g = _tavolo(5);
      g.deal();
      _mazzo(g, ['fascista', 'fascista', 'liberale']);
      _nomina(g);
      _vota(g);
      expect(g.intent(g.presidente!, 'scarta', {'politica': 2}), isNull);
      expect(g.manoCancelliere, ['fascista', 'fascista']);
      expect(g.intent(g.cancelliere!, 'promulga', {'politica': 0}), isNull);
      expect(g.fascisti, 1);
      expect(g.scarti, ['liberale', 'fascista']);
    });

    test('scartare o promulgare fuori fase è rifiutato', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.intent('p0', 'scarta', {'politica': 'fascista'}),
          'Non è il momento di scartare');
      expect(g.intent('p0', 'promulga', {'politica': 'fascista'}),
          'Non è il momento di promulgare');
      _nomina(g);
      _vota(g);
      expect(g.intent(g.presidente!, 'promulga', {'politica': 'fascista'}),
          'Non è il momento di promulgare');
      expect(g.intent(g.presidente!, 'scarta', {'politica': 'hitler'}),
          'Non hai quella politica in mano');
      expect(g.intent(g.presidente!, 'scarta', {}),
          'Non hai quella politica in mano');
    });

    test('con meno di 3 politiche nel mazzo si rimescolano gli scarti', () {
      final g = _tavolo(5);
      g.deal();
      g.deck
        ..clear()
        ..addAll(['liberale', 'fascista']);
      g.scarti
        ..clear()
        ..addAll([for (var i = 0; i < 9; i++) 'fascista', 'liberale']);
      _nomina(g);
      _vota(g);
      expect(g.sub, 'legislativa');
      expect(g.manoPresidente.length, 3);
      expect(g.scarti, isEmpty, reason: 'gli scarti sono rientrati nel mazzo');
      expect(g.deck.length, 9);
      expect(g.log.any((l) => l.contains('si rimescolano gli scarti')), isTrue);
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — poteri presidenziali', () {
    test('la 1ª e la 2ª politica fascista non danno poteri', () {
      final g = _tavolo(5);
      g.deal();
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      expect(g.fascisti, 1);
      expect(g.potere, isNull);
      expect(g.sub, 'elezione');
    });

    test('con 7 giocatori la 3ª politica fascista apre l\'Indagine', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, fascisti: 2);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      expect(g.fascisti, 3);
      expect(g.sub, 'potere');
      expect(g.potere, 'indaga');
      expect(g.publicView()['potere'], 'indaga');
      expect(g.publicView()['attesa'], g.presidente);
    });

    test('con 5-6 giocatori la 3ª politica fascista fa sbirciare la pila', () {
      final g = _tavolo(6);
      g.deal();
      _quasi(g, fascisti: 2);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      expect(g.fascisti, 3);
      expect(g.sub, 'potere');
      expect(g.potere, 'sbircia');
      expect(g.publicView()['potere'], 'sbircia');
      expect(g.publicView()['attesa'], g.presidente);
      // Il Presidente vede le tre in cima, il resto del tavolo no.
      final pres = g.presidente!;
      final cima = g.deck.take(3).toList(growable: false);
      expect(cima.length, 3);
      expect(_lista(g.privateView(pres)['sbirciate']), cima);
      for (final s in g.seats) {
        if (s.id == pres) continue;
        expect(g.privateView(s.id).containsKey('sbirciate'), isFalse,
            reason: 'sbirciate in ${s.id}');
        expect(jsonEncode(g.viewFor(s.id)).contains('sbirciate'), isFalse);
      }
      expect(jsonEncode(g.publicView()).contains('sbirciate'), isFalse);
      // Solo il Presidente chiude il potere, e la pila non è stata toccata.
      final altro = g.seats.firstWhere((s) => s.id != pres).id;
      expect(g.intent(altro, 'sbircia'), 'Solo il Presidente può sbirciare le politiche');
      expect(g.intent(pres, 'indaga', {'bersaglio': altro}),
          'Non c\'è un\'indagine in corso');
      expect(g.intent(pres, 'sbircia'), isNull);
      expect(g.sub, 'elezione');
      expect(g.potere, isNull);
      expect(g.deck.take(3).toList(growable: false), cima,
          reason: 'la sbirciata non consuma politiche');
      expect(g.privateView(pres).containsKey('sbirciate'), isFalse);
    });

    test('con 5-6 giocatori la 4ª politica fascista apre l\'Indagine', () {
      final g = _tavolo(6);
      g.deal();
      _quasi(g, fascisti: 3);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      expect(g.fascisti, 4);
      expect(g.sub, 'potere');
      expect(g.potere, 'indaga');
    });

    test('l\'Indagine distingue fascista da liberale, non Hitler', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, fascisti: 2);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      final pres = g.presidente!;
      final hitler = _chi(g, 'hitler');
      final fascista = g.seats
          .firstWhere((s) => g.ruoli[s.id] == 'fascista' && s.id != pres)
          .id;
      final liberale = g.seats
          .firstWhere((s) => g.ruoli[s.id] == 'liberale' && s.id != pres)
          .id;

      // Solo il Presidente indaga, e non se stesso.
      expect(g.intent('nessuno', 'indaga', {'bersaglio': liberale}),
          'Solo il Presidente può indagare');
      final nonPres = g.seats.firstWhere((s) => s.id != pres).id;
      expect(g.intent(nonPres, 'indaga', {'bersaglio': liberale}),
          'Solo il Presidente può indagare');
      expect(g.intent(pres, 'indaga', {'bersaglio': pres}),
          'Non puoi indagare te stesso');
      expect(g.intent(pres, 'indaga', {}), 'Scegli un giocatore da indagare');

      expect(g.intent(pres, 'indaga', {'bersaglio': liberale}), isNull);
      expect(g.privateView(pres)['indagini'][liberale], 'liberale');
      expect(g.sub, 'elezione');
      expect(g.potere, isNull);
      expect(g.indagato, liberale);
      expect(g.presidente, isNot(pres));

      // Hitler risulta un fascista come gli altri: nessun "hitler" in vista.
      String indagaCon(String presidente, String bersaglio) {
        g.presidente = presidente;
        g.potere = 'indaga';
        g.sub = 'potere';
        expect(g.intent(presidente, 'indaga', {'bersaglio': bersaglio}), isNull);
        return '${g.privateView(presidente)['indagini'][bersaglio]}';
      }

      final p2 = g.seats.firstWhere((s) => s.id != hitler).id;
      expect(indagaCon(p2, hitler), 'fascista');

      final p3 = g.seats
          .firstWhere((s) => s.id != hitler && s.id != fascista)
          .id;
      expect(indagaCon(p3, fascista), 'fascista');

      for (final s in g.seats) {
        final ind = ((g.viewFor(s.id)['me'] as Map)['indagini'] as Map);
        for (final esito in ind.values) {
          expect(['fascista', 'liberale'], contains('$esito'),
              reason: 'nessun esito di indagine dice "hitler"');
        }
      }
      expect(g.phase, PartyPhase.playing);
    });

    test('la 4ª politica fascista apre l\'Esecuzione', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, fascisti: 3);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      expect(g.fascisti, 4);
      expect(g.sub, 'potere');
      expect(g.potere, 'esecuzione');
    });

    test('l\'Esecuzione toglie un giocatore dal tavolo', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, fascisti: 3);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      final pres = g.presidente!;
      final bersaglio =
          g.seats.firstWhere((s) => g.ruoli[s.id] == 'liberale').id;
      expect(g.intent(pres, 'esecuzione', {'bersaglio': pres}),
          'Non puoi giustiziare te stesso');
      expect(g.intent(pres, 'esecuzione', {'bersaglio': 'nessuno'}),
          'Bersaglio non valido');
      expect(g.intent(pres, 'indaga', {'bersaglio': bersaglio}),
          'Non c\'è un\'indagine in corso');
      expect(g.intent(pres, 'esecuzione', {'bersaglio': bersaglio}), isNull);
      expect(g.seat(bersaglio)!.out, isTrue);
      expect(g.phase, PartyPhase.playing, reason: 'non era Hitler');
      expect(g.sub, 'elezione');
      expect(g.presidente, isNot(pres));
      expect(g.presidente, isNot(bersaglio));
      expect(g.candidatiLegali(), isNot(contains(bersaglio)));
      // Chi è fuori non vota più.
      _nomina(g);
      expect(g.intent(bersaglio, 'voto', {'si': true}), 'Non sei più in gioco');
    });

    test('giustiziare Hitler fa vincere subito i Liberali', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, fascisti: 3);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      final hitler = _chi(g, 'hitler');
      expect(g.sub, 'potere');
      expect(g.intent(g.presidente!, 'esecuzione', {'bersaglio': hitler}),
          isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'liberali');
      expect('${res['motivo']}', contains('Hitler'));
      expect(g.seat(hitler)!.out, isTrue);
    });

    test('la 5ª politica fascista dà una seconda Esecuzione', () {
      final g = _tavolo(6);
      g.deal();
      _quasi(g, fascisti: 4);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      expect(g.fascisti, 5);
      expect(g.sub, 'potere');
      expect(g.potere, 'esecuzione');
      final pres = g.presidente!;
      final nonHitler = g.seats
          .firstWhere((s) => g.ruoli[s.id] == 'liberale' && s.id != pres)
          .id;
      expect(g.intent(g.presidente!, 'esecuzione', {'bersaglio': nonHitler}),
          isNull);
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'elezione');
    });

    test('una politica liberale non dà poteri', () {
      final g = _tavolo(6);
      g.deal();
      _quasi(g, fascisti: 3);
      _mazzo(g, ['liberale', 'liberale', 'fascista']);
      _governo(g);
      expect(g.liberali, 1);
      expect(g.potere, isNull);
      expect(g.sub, 'elezione');
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — vittorie', () {
    test('cinque politiche liberali: vincono i Liberali', () {
      final g = _tavolo(5);
      g.deal();
      _quasi(g, liberali: 4, fascisti: 1);
      _mazzo(g, ['liberale', 'liberale', 'fascista']);
      _governo(g, scarta: 'fascista', promulga: 'liberale');
      expect(g.liberali, 5);
      expect(g.phase, PartyPhase.over);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'liberali');
      expect('${res['motivo']}', 'Cinque politiche liberali');
      expect(g.sub, 'over');
    });

    test('sei politiche fasciste: vincono i Fascisti', () {
      final g = _tavolo(5);
      g.deal();
      _quasi(g, liberali: 1, fascisti: 5);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      // Evitiamo che il Cancelliere sia Hitler: qui si misura solo il mazzo.
      final hitler = _chi(g, 'hitler');
      g.presidente = g.seats.firstWhere((s) => s.id != hitler).id;
      g.presidentePrecedente = null;
      g.cancellierePrecedente = null;
      final canc = g.seats
          .firstWhere((s) => s.id != hitler && s.id != g.presidente)
          .id;
      _nomina(g, chi: canc);
      _vota(g);
      expect(g.sub, 'legislativa');
      expect(g.intent(g.presidente!, 'scarta', {'politica': 'fascista'}),
          isNull);
      expect(g.intent(g.cancelliere!, 'promulga', {'politica': 'fascista'}),
          isNull);
      expect(g.fascisti, 6);
      expect(g.phase, PartyPhase.over);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'fascisti');
      expect('${res['motivo']}', 'Sei politiche fasciste');
      expect(g.potere, isNull, reason: 'la partita è finita');
    });

    test('Hitler Cancelliere con 3 fasciste in tavola: vincono i Fascisti', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, liberali: 1, fascisti: 3);
      final hitler = _chi(g, 'hitler');
      g.presidente = g.seats.firstWhere((s) => s.id != hitler).id;
      g.presidentePrecedente = null;
      g.cancellierePrecedente = null;
      _nomina(g, chi: hitler);
      _vota(g);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      expect(res['vincitore'], 'fascisti');
      expect('${res['motivo']}', contains('Hitler'));
      expect(g.manoPresidente, isEmpty, reason: 'nessuna sessione legislativa');
    });

    test('Hitler Cancelliere con meno di 3 fasciste non fa vincere nessuno', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, liberali: 1, fascisti: 2);
      final hitler = _chi(g, 'hitler');
      g.presidente = g.seats.firstWhere((s) => s.id != hitler).id;
      g.presidentePrecedente = null;
      g.cancellierePrecedente = null;
      _nomina(g, chi: hitler);
      _vota(g);
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'legislativa');
    });

    test('la rivelazione finale mostra tutti i ruoli a tutti', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, liberali: 4);
      _mazzo(g, ['liberale', 'liberale', 'fascista']);
      _governo(g, scarta: 'fascista', promulga: 'liberale');
      expect(g.phase, PartyPhase.over);
      final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
      final ruoli = (res['ruoli'] as List)
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      expect(ruoli.length, 7);
      expect(
          ruoli.map((r) => r['ruolo']).toList()..sort(),
          g.ruoli.values.toList()..sort());
      for (final r in ruoli) {
        expect(r['nome'], g.seat('${r['seat']}')!.name);
      }
      // La stessa rivelazione arriva identica a ogni telefono.
      expect(jsonEncode(g.viewFor('p0')['public']['result']),
          jsonEncode(g.viewFor('p6')['public']['result']));
    });

    test('a partita finita nessuno può più agire', () {
      final g = _tavolo(5);
      g.deal();
      _quasi(g, liberali: 4);
      _mazzo(g, ['liberale', 'liberale', 'fascista']);
      _governo(g, scarta: 'fascista', promulga: 'liberale');
      expect(g.intent('p0', 'candidato', {'bersaglio': 'p1'}),
          'La partita è finita');
      expect(g.intent('p0', 'voto', {'si': true}), 'La partita è finita');
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — seat che spariscono', () {
    test('il Presidente che sparisce durante il voto non blocca il tavolo', () {
      final g = _tavolo(6);
      g.deal();
      _nomina(g);
      expect(g.sub, 'voto');
      final pres = g.presidente!;
      expect(g.intent(pres, 'voto', {'si': true}), isNull);
      g.eliminate(pres);
      // Il governo non può nascere: si torna a votare un Presidente nuovo.
      expect(g.sub, 'elezione');
      expect(g.cancelliere, isNull);
      expect(g.voti, isEmpty);
      expect(g.manoPresidente, isEmpty);
      expect(g.privateView(pres).containsKey('mano'), isFalse);
      expect(g.presidente, isNot(pres));
      expect(g.seat(g.presidente!)!.out, isFalse);
      expect(g.publicView()['attesa'], g.presidente);
      _tavoloNonBloccato(g);
    });

    test('il Cancelliere che sparisce in sessione legislativa non blocca', () {
      final g = _tavolo(6);
      g.deal();
      _nomina(g);
      _vota(g);
      expect(g.sub, 'legislativa');
      final pres = g.presidente!;
      final canc = g.cancelliere!;
      g.eliminate(canc);
      expect(g.sub, 'elezione');
      expect(g.cancelliere, isNull);
      expect(g.manoPresidente, isEmpty,
          reason: 'le politiche non restano in mano a nessuno');
      expect(g.manoCancelliere, isEmpty);
      expect(g.presidente, isNot(canc));
      expect(g.presidente, isNot(pres),
          reason: 'la presidenza gira al prossimo seat vivo');
      expect(g.seat(g.presidente!)!.out, isFalse);
      expect(g.publicView()['attesa'], g.presidente);
      _tavoloNonBloccato(g);
    });

    test('il Cancelliere che sparisce con le due politiche in mano non blocca',
        () {
      final g = _tavolo(6);
      g.deal();
      _nomina(g);
      _vota(g);
      final pres = g.presidente!;
      expect(g.intent(pres, 'scarta', {'politica': 0}), isNull);
      expect(g.sub, 'legislativa2');
      final canc = g.cancelliere!;
      g.eliminate(canc);
      expect(g.sub, 'elezione');
      expect(g.cancelliere, isNull);
      expect(g.manoCancelliere, isEmpty);
      expect(g.presidente, isNot(canc));
      expect(g.seat(g.presidente!)!.out, isFalse);
      _tavoloNonBloccato(g);
    });

    test('il Presidente che sparisce mentre usa il potere non blocca', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, fascisti: 2);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      expect(g.potere, 'indaga');
      final pres = g.presidente!;
      g.eliminate(pres);
      expect(g.sub, 'elezione');
      expect(g.potere, isNull);
      expect(g.presidente, isNot(pres));
      _tavoloNonBloccato(g);
    });

    test('un seat uscito non scarta, non promulga, non indaga, non giustizia',
        () {
      // scarta
      final a = _tavolo(6);
      a.deal();
      _nomina(a);
      _vota(a);
      expect(a.sub, 'legislativa');
      final presA = a.presidente!;
      a.seat(presA)!.out = true;
      expect(a.intent(presA, 'scarta', {'politica': 0}),
          'Non sei più in gioco');
      expect(a.sub, 'legislativa');

      // promulga
      final b = _tavolo(6);
      b.deal();
      _nomina(b);
      _vota(b);
      final presB = b.presidente!;
      expect(b.intent(presB, 'scarta', {'politica': 0}), isNull);
      final cancB = b.cancelliere!;
      b.seat(cancB)!.out = true;
      expect(b.intent(cancB, 'promulga', {'politica': 0}),
          'Non sei più in gioco');
      expect(b.sub, 'legislativa2');

      // indaga
      final c = _tavolo(7);
      c.deal();
      _quasi(c, fascisti: 2);
      _mazzo(c, ['fascista', 'fascista', 'fascista']);
      _governo(c);
      expect(c.potere, 'indaga');
      final presC = c.presidente!;
      final tgtC = c.seats.firstWhere((s) => s.id != presC).id;
      c.seat(presC)!.out = true;
      expect(c.intent(presC, 'indaga', {'bersaglio': tgtC}),
          'Non sei più in gioco');
      expect(c.indagato, isNull);

      // esecuzione
      final d = _tavolo(7);
      d.deal();
      _quasi(d, fascisti: 3);
      _mazzo(d, ['fascista', 'fascista', 'fascista']);
      _governo(d);
      expect(d.potere, 'esecuzione');
      final presD = d.presidente!;
      final tgtD = d.seats.firstWhere((s) => s.id != presD).id;
      d.seat(presD)!.out = true;
      expect(d.intent(presD, 'esecuzione', {'bersaglio': tgtD}),
          'Non sei più in gioco');
      expect(d.seat(tgtD)!.out, isFalse);
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — segretezza', () {
    test('la vista pubblica non rivela ruoli né mani', () {
      final g = _tavolo(8);
      g.deal();
      final pub = jsonEncode(g.publicView());
      expect(pub.contains('"ruolo"'), isFalse);
      expect(pub.contains('"conosci"'), isFalse);
      expect(pub.contains('"mano"'), isFalse);
      expect(pub.contains('"indagini"'), isFalse);
      expect(pub.contains('"nomeRuolo"'), isFalse);
      expect(g.publicView()['result'], isNull);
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

    test('le tre politiche del Presidente restano sue', () {
      final g = _tavolo(5);
      g.deal();
      _nomina(g);
      _vota(g);
      expect(g.sub, 'legislativa');
      final pres = g.presidente!;
      for (final s in g.seats) {
        final mia = s.id == pres;
        expect(g.privateView(s.id).containsKey('mano'), mia,
            reason: 'mano in ${s.id}');
        expect(jsonEncode(g.viewFor(s.id)).contains('"mano"'), mia,
            reason: 'mano nella vista di ${s.id}');
      }
      expect(jsonEncode(g.publicView()).contains('"mano"'), isFalse);
      // Lo scarto non passa al Cancelliere, che riceve solo le altre due.
      expect(g.intent(pres, 'scarta', {'politica': g.manoPresidente.first}),
          isNull);
      final canc = g.cancelliere!;
      for (final s in g.seats) {
        final mia = s.id == canc;
        expect(g.privateView(s.id).containsKey('mano'), mia,
            reason: 'mano in ${s.id} dopo lo scarto');
      }
      expect(jsonEncode(g.publicView()).contains('"mano"'), isFalse);
      expect(jsonEncode(g.publicView()).contains('"scarti"'), isTrue,
          reason: 'il numero degli scarti è pubblico');
      expect((g.publicView()['scarti'] as num).toInt(), 1);
    });

    test('l\'ordine del mazzo non esce dalla pila', () {
      final g = _tavolo(6);
      g.deal();
      _mazzo(g, ['fascista', 'fascista', 'liberale']);
      final cima = jsonEncode(g.deck.take(3).toList());
      expect(jsonEncode(g.publicView()).contains(cima), isFalse);
      for (final s in g.seats) {
        expect(jsonEncode(g.viewFor(s.id)).contains(cima), isFalse,
            reason: 'la cima del mazzo non è in ${s.id}');
        expect(g.privateView(s.id).containsKey('deck'), isFalse);
      }
      expect(g.publicView().containsKey('deck'), isFalse);
      expect(g.privateView('p0').containsKey('mano'), isFalse);
    });

    test('l\'esito dell\'indagine è solo del Presidente', () {
      final g = _tavolo(7);
      g.deal();
      _quasi(g, fascisti: 2);
      _mazzo(g, ['fascista', 'fascista', 'fascista']);
      _governo(g);
      final pres = g.presidente!;
      final liberale = g.seats
          .firstWhere((s) => g.ruoli[s.id] == 'liberale' && s.id != pres)
          .id;
      expect(g.intent(pres, 'indaga', {'bersaglio': liberale}), isNull);
      for (final s in g.seats) {
        final indagini =
            ((g.viewFor(s.id)['me'] as Map)['indagini'] as Map).cast<String, dynamic>();
        if (s.id == pres) {
          expect(indagini[liberale], 'liberale');
        } else {
          expect(indagini, isEmpty,
              reason: 'nessun esito di indagine in ${s.id}');
        }
      }
      expect(jsonEncode(g.publicView()).contains('"indagini"'), isFalse);
      // Il tavolo sa chi è stato indagato, non cosa è uscito.
      expect(g.publicView()['indagato'], liberale);
    });

    test('una partita intera non fa trapelare nulla prima della fine', () {
      final g = _tavolo(9);
      g.deal();
      _giocaTutta(g, controllo: (g) {
        final pub = jsonEncode(g.publicView());
        expect(pub.contains('"ruolo"'), isFalse);
        expect(pub.contains('"mano"'), isFalse);
        expect(pub.contains('"conosci"'), isFalse);
        for (final s in g.seats) {
          expect('"ruolo"'.allMatches(jsonEncode(g.viewFor(s.id))).length, 1);
          if (g.sub == 'legislativa') {
            expect(g.privateView(s.id).containsKey('mano'),
                s.id == g.presidente);
          }
          if (g.sub == 'legislativa2') {
            expect(g.privateView(s.id).containsKey('mano'),
                s.id == g.cancelliere);
          }
        }
      });
      expect(g.phase, PartyPhase.over);
    });
  });

  // --------------------------------------------------------------------------
  group('Secret Hitler — partita completa', () {
    test('azioni sconosciute non fanno danni', () {
      final g = _tavolo(5);
      g.deal();
      expect(g.intent('p0', 'balla'), 'Azione sconosciuta');
      expect(g.intent('p0', 'next'), 'Azione sconosciuta');
    });

    test('una partita giocata fino in fondo arriva a un vincitore', () {
      for (var i = 0; i < 12; i++) {
        final g = SecretHitlerGame(seats: [], rng: Random(100 + i));
        for (var p = 0; p < 5 + (i % 6); p++) {
          g.addPlayer('p$p', 'Gioc$p');
        }
        g.deal();
        _giocaTutta(g);
        expect(g.phase, PartyPhase.over, reason: 'seme $i');
        final res = (g.publicView()['result'] as Map).cast<String, dynamic>();
        expect(['liberali', 'fascisti'], contains(res['vincitore']));
        expect('${res['motivo']}', isNotEmpty);
        final ruoli = res['ruoli'] as List;
        expect(ruoli.length, g.seats.length);
        // Coerenza fra motivo e contatori.
        final mot = '${res['motivo']}';
        if (mot == 'Cinque politiche liberali') expect(g.liberali, 5);
        if (mot == 'Sei politiche fasciste') expect(g.fascisti, 6);
        if (res['vincitore'] == 'liberali' && mot.contains('Hitler')) {
          expect(g.ruoli[_chi(g, 'hitler')], 'hitler');
          expect(g.seat(_chi(g, 'hitler'))!.out, isTrue);
        }
        // La rivelazione arriva identica a tutti.
        expect(jsonEncode(g.viewFor('p0')['public']['result']),
            jsonEncode(g.viewFor(g.seats.last.id)['public']['result']));
      }
    });
  });
}

/// Il tavolo non è bloccato: almeno un seat ancora in gioco riesce a giocare
/// una mossa legale nella fase in corso.
void _tavoloNonBloccato(SecretHitlerGame g) {
  expect(g.phase, PartyPhase.playing, reason: 'la partita deve continuare');
  var mosseValide = 0;
  for (final s in g.active.toList(growable: false)) {
    if (g.phase != PartyPhase.playing) break;
    final String? esito;
    switch (g.sub) {
      case 'elezione':
        final c = g.candidatiLegali();
        esito = c.isEmpty
            ? 'nessun candidato'
            : g.intent(s.id, 'candidato', {'bersaglio': c.first});
        break;
      case 'voto':
        esito = g.intent(s.id, 'voto', {'si': true});
        break;
      case 'legislativa':
        esito = g.intent(s.id, 'scarta', {'politica': 0});
        break;
      case 'legislativa2':
        esito = g.intent(s.id, 'promulga', {'politica': 0});
        break;
      case 'potere':
        if (g.potere == 'sbircia') {
          esito = g.intent(s.id, 'sbircia');
        } else {
          final tgt =
              g.active.firstWhere((x) => x.id != s.id, orElse: () => s).id;
          esito = g.intent(s.id, g.potere!, {'bersaglio': tgt});
        }
        break;
      default:
        esito = 'fase chiusa: ${g.sub}';
    }
    if (esito == null) mosseValide++;
  }
  expect(mosseValide, greaterThan(0),
      reason: 'nessun seat vivo riesce a giocare: il tavolo è bloccato');
}

/// Gioca una partita intera con mosse sempre legali.
void _giocaTutta(SecretHitlerGame g, {void Function(SecretHitlerGame)? controllo}) {
  var passi = 0;
  while (g.phase == PartyPhase.playing && passi++ < 800) {
    controllo?.call(g);
    switch (g.sub) {
      case 'elezione':
        final c = g.candidatiLegali();
        expect(c, isNotEmpty, reason: 'esiste sempre un candidato legale');
        expect(
            g.intent(g.presidente!, 'candidato', {'bersaglio': c.first}), isNull);
        break;
      case 'voto':
        for (final s in g.active.toList()) {
          g.intent(s.id, 'voto', {'si': true});
        }
        break;
      case 'legislativa':
        expect(
            g.intent(g.presidente!, 'scarta',
                {'politica': g.manoPresidente.first}),
            isNull);
        break;
      case 'legislativa2':
        expect(
            g.intent(g.cancelliere!, 'promulga',
                {'politica': g.manoCancelliere.first}),
            isNull);
        break;
      case 'potere':
        final pres = g.presidente!;
        if (g.potere == 'sbircia') {
          expect(g.intent(pres, 'sbircia'), isNull);
          break;
        }
        final tgt = g.active.firstWhere((s) => s.id != pres).id;
        expect(g.intent(pres, g.potere!, {'bersaglio': tgt}), isNull);
        break;
      default:
        fail('fase sconosciuta: ${g.sub}');
    }
  }
  expect(g.phase, PartyPhase.over, reason: 'la partita deve finire');
}
