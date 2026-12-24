import 'dart:convert';
import 'dart:math';

import 'package:game_codenames/codenames.dart';
import 'package:game_codenames/rules.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

CodenamesGame _tavolo(int n, {int seed = 7}) {
  final g = CodenamesGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Prima carta ancora coperta del colore richiesto.
int _carta(CodenamesGame g, String colore, {Set<int>? salta}) {
  for (var i = 0; i < g.chiave.length; i++) {
    if (g.chiave[i] != colore) continue;
    if (g.scoperte[i]) continue;
    if (salta != null && salta.contains(i)) continue;
    return i;
  }
  return -1;
}

/// Indice della prima carta ancora coperta in assoluto.
int _coperta(CodenamesGame g) {
  for (var i = 0; i < g.scoperte.length; i++) {
    if (!g.scoperte[i]) return i;
  }
  return -1;
}

/// Passa il turno ai rossi scoprendo una carta neutra.
void _passaAiRossi(CodenamesGame g) {
  expect(g.intent('p0', 'indizio', {'parola': 'neutro', 'numero': 1}), isNull);
  final i = _carta(g, codenamesNeutro);
  expect(g.intent('p1', 'scegli', {'indice': i}), isNull);
  expect(g.squadraAttiva, codenamesRosso);
}

void main() {
  group('Codenames — preparazione', () {
    test('il mazzo ha almeno 80 sostantivi tutti diversi', () {
      expect(codenamesParole.length, greaterThanOrEqualTo(80));
      expect(codenamesParole.toSet().length, codenamesParole.length);
    });

    test('deal() prepara 25 parole, la chiave e le squadre', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turno');
      expect(g.phaseName, 'turno');
      expect(g.parole.length, 25);
      expect(g.parole.toSet().length, 25);
      for (final p in g.parole) {
        expect(codenamesParole, contains(p));
      }
      expect(g.chiave.length, 25);
      expect(g.chiave.where((c) => c == codenamesBlu).length, 9);
      expect(g.chiave.where((c) => c == codenamesRosso).length, 8);
      expect(g.chiave.where((c) => c == codenamesNeutro).length, 7);
      expect(g.chiave.where((c) => c == codenamesAssassino).length, 1);
      expect(g.scoperte.every((s) => s == false), isTrue);
      expect(g.squadraAttiva, codenamesBlu);
      expect(g.indizioParola, isNull);
      expect(g.tentativiRimasti, 0);
    });

    test('le squadre sono divise per ordine di seduta, 4–8 giocatori', () {
      const attese = {4: 2, 5: 2, 6: 3, 7: 3, 8: 4};
      attese.forEach((n, blu) {
        final g = _tavolo(n);
        g.deal();
        expect(g.phase, PartyPhase.playing, reason: '$n giocatori');
        expect(g.membriDi(codenamesBlu).length, blu, reason: '$n giocatori');
        expect(g.membriDi(codenamesRosso).length, n - blu, reason: '$n');
        expect(g.capitani[codenamesBlu], 'p0');
        expect(g.capitani[codenamesRosso], 'p$blu');
        // Il primo seat di ogni squadra è il capitano, gli altri agenti.
        expect(g.ruolo['p0'], 'capitano');
        expect(g.ruolo['p$blu'], 'capitano');
        for (var i = 0; i < n; i++) {
          if (i == 0 || i == blu) continue;
          expect(g.ruolo['p$i'], 'agente');
        }
        expect(g.totaliDi(codenamesBlu), 9);
        expect(g.totaliDi(codenamesRosso), 8);
      });
    });

    test('con un solo giocatore la partita non parte', () {
      final g = _tavolo(1);
      g.deal();
      expect(g.phase, PartyPhase.lobby);
      expect(g.capitani[codenamesRosso], isNull);
    });

    test('deal() si può ripetere per la rivincita', () {
      final g = _tavolo(4);
      g.deal();
      final prime = g.parole.toList();
      g.intent('p0', 'indizio', {'parola': 'prova', 'numero': 2});
      g.intent('p1', 'scegli', {'indice': _carta(g, codenamesBlu)});
      expect(g.sub, 'indovinare');
      expect(g.publicView()['rimaste'][codenamesBlu], 8);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'turno');
      expect(g.scoperte.every((s) => s == false), isTrue);
      expect(g.risultato, isNull);
      expect(g.squadraAttiva, codenamesBlu);
      expect(g.parole.length, 25);
      expect(prime.length, 25);
    });

    test('nobody can act before the match starts', () {
      final g = _tavolo(4);
      expect(g.intent('p0', 'indizio', {'parola': 'x', 'numero': 1}),
          'La partita non è ancora iniziata');
    });
  });

  group('Codenames — chi può fare cosa', () {
    test('solo il capitano della squadra di turno dà l\'indizio', () {
      final g = _tavolo(4);
      g.deal();
      // p1 è agente dei blu, p2 capitano dei rossi.
      expect(g.intent('p1', 'indizio', {'parola': 'animale', 'numero': 1}),
          'Solo il capitano può dare l\'indizio');
      expect(g.intent('p2', 'indizio', {'parola': 'animale', 'numero': 1}),
          'Solo il capitano può dare l\'indizio');
      expect(g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 1}),
          isNull);
      expect(g.sub, 'indovinare');
      // Un secondo indizio nello stesso turno non si dà.
      expect(g.intent('p0', 'indizio', {'parola': 'altro', 'numero': 2}),
          'L\'indizio è già stato dato');
    });

    test('un indizio vuoto o con numero non valido viene rifiutato', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.intent('p0', 'indizio', {'parola': '   ', 'numero': 1}),
          'Scrivi una parola per l\'indizio');
      expect(g.intent('p0', 'indizio', {'numero': 1}),
          'Scrivi una parola per l\'indizio');
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': 0}),
          'Il numero deve essere almeno 1');
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': -3}),
          'Il numero deve essere almeno 1');
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': 'tanti'}),
          'Numero non valido');
      expect(g.intent('p0', 'indizio', {'parola': 'casa'}), 'Numero non valido');
      expect(g.sub, 'turno');
      // Il numero può arrivare anche come stringa (JSON).
      expect(g.intent('p0', 'indizio', {'parola': ' casa ', 'numero': '2'}),
          isNull);
      expect(g.indizioParola, 'casa');
      expect(g.indizioNumero, 2);
    });

    test('non si indovina prima dell\'indizio, né fuori dalla propria squadra',
        () {
      final g = _tavolo(4);
      g.deal();
      expect(g.intent('p1', 'scegli', {'indice': 0}),
          'Prima il capitano deve dare l\'indizio');
      expect(g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 2}),
          isNull);
      // I rossi non sono di turno.
      expect(g.intent('p2', 'scegli', {'indice': 0}),
          'Non è il turno della tua squadra');
      expect(g.intent('p3', 'scegli', {'indice': 0}),
          'Non è il turno della tua squadra');
      // Un indice inesistente non è una carta.
      expect(g.intent('p1', 'scegli', {'indice': 25}), 'Carta non valida');
      expect(g.intent('p1', 'scegli', {'indice': -1}), 'Carta non valida');
      expect(g.intent('p1', 'scegli', {}), 'Carta non valida');
      expect(g.intent('p1', 'scegli', {'indice': 'zero'}), 'Carta non valida');
      // Chi non gioca non tocca nulla.
      expect(g.intent('sconosciuto', 'scegli', {'indice': 0}),
          'Giocatore non valido');
      // Anche il capitano della squadra di turno può indovinare.
      final i = _carta(g, codenamesBlu);
      expect(g.intent('p0', 'scegli', {'indice': i}), isNull);
      expect(g.scoperte[i], isTrue);
    });

    test('una carta già scoperta non si tocca più', () {
      final g = _tavolo(4);
      g.deal();
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 3});
      final i = _carta(g, codenamesBlu);
      expect(g.intent('p1', 'scegli', {'indice': i}), isNull);
      expect(g.intent('p1', 'scegli', {'indice': i}), 'Carta già scoperta');
      expect(g.intent('p0', 'scegli', {'indice': i}), 'Carta già scoperta');
    });

    test('un\'azione sconosciuta viene rifiutata', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.intent('p0', 'balla'), 'Azione sconosciuta');
    });
  });

  group('Codenames — tentativi e passaggio di turno', () {
    test('il numero dell\'indizio dà numero + 1 tentativi', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 2}),
          isNull);
      expect(g.tentativiTotali, 3);
      expect(g.tentativiRimasti, 3);
      expect(g.publicView()['tentativiTotali'], 3);
      expect(g.publicView()['tentativiRimasti'], 3);
      expect(g.publicView()['indizio'], {'parola': 'animale', 'numero': 2});
    });

    test('indovinare una propria carta tiene il turno e consuma un tentativo',
        () {
      final g = _tavolo(4);
      g.deal();
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 2});
      final i = _carta(g, codenamesBlu);
      expect(g.intent('p1', 'scegli', {'indice': i}), isNull);
      expect(g.sub, 'indovinare');
      expect(g.squadraAttiva, codenamesBlu);
      expect(g.tentativiRimasti, 2);
      expect(g.rimasteDi(codenamesBlu), 8);
      // La carta è pubblica: il suo colore compare nel publicView.
      final griglia = g.publicView()['griglia'] as List;
      expect((griglia[i] as Map)['colore'], codenamesBlu);
      expect((griglia[i] as Map)['scoperta'], true);
    });

    test('finiti i tentativi il turno passa all\'altra squadra', () {
      final g = _tavolo(4);
      g.deal();
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 1});
      expect(g.tentativiRimasti, 2);
      final primo = _carta(g, codenamesBlu);
      expect(g.intent('p1', 'scegli', {'indice': primo}), isNull);
      expect(g.sub, 'indovinare');
      expect(g.tentativiRimasti, 1);
      final secondo = _carta(g, codenamesBlu, salta: {primo});
      expect(g.intent('p1', 'scegli', {'indice': secondo}), isNull);
      expect(g.sub, 'turno');
      expect(g.squadraAttiva, codenamesRosso);
      expect(g.indizioParola, isNull);
      expect(g.tentativiRimasti, 0);
    });

    test('una carta neutra chiude il turno', () {
      final g = _tavolo(4);
      g.deal();
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 3});
      final i = _carta(g, codenamesNeutro);
      expect(g.intent('p1', 'scegli', {'indice': i}), isNull);
      expect(g.scoperte[i], isTrue);
      expect(g.sub, 'turno');
      expect(g.squadraAttiva, codenamesRosso);
      expect(g.rimasteDi(codenamesNeutro), 6);
      // I rossi ora possono dare il loro indizio.
      expect(g.intent('p0', 'indizio', {'parola': 'x', 'numero': 1}),
          'Solo il capitano può dare l\'indizio');
      expect(g.intent('p2', 'indizio', {'parola': 'frutta', 'numero': 1}),
          isNull);
      expect(g.sub, 'indovinare');
    });

    test('una carta dell\'altra squadra la regala all\'avversario', () {
      final g = _tavolo(4);
      g.deal();
      final bluPrima = g.rimasteDi(codenamesBlu);
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 3});
      final i = _carta(g, codenamesRosso);
      expect(g.intent('p1', 'scegli', {'indice': i}), isNull);
      expect(g.scoperte[i], isTrue);
      expect(g.rimasteDi(codenamesRosso), 7);
      expect(g.rimasteDi(codenamesBlu), bluPrima);
      expect(g.squadraAttiva, codenamesRosso);
      expect(g.sub, 'turno');
    });

    test('la squadra può fermarsi e passare la mano', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.intent('p0', 'ferma'), 'Non c\'è un turno da fermare');
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 3});
      expect(g.intent('p2', 'ferma'), 'Solo la squadra di turno può fermarsi');
      expect(g.intent('p1', 'ferma'), isNull);
      expect(g.squadraAttiva, codenamesRosso);
      expect(g.sub, 'turno');
      expect(g.tentativiRimasti, 0);
    });
  });

  group('Codenames — assassino e vittoria', () {
    test('chi scopre l\'assassino perde all\'istante', () {
      final g = _tavolo(4);
      g.deal();
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 3});
      final i = g.chiave.indexOf(codenamesAssassino);
      expect(g.intent('p1', 'scegli', {'indice': i}), isNull);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.phaseName, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], codenamesRosso);
      expect('${res['motivo']}', contains('assassino'));
      // La chiave si rivela tutta.
      expect((g.publicView()['chiave'] as List).length, 25);
      // E nessuno gioca più.
      expect(g.intent('p1', 'scegli', {'indice': _coperta(g)}),
          'La partita è finita');
    });

    test('i blu vincono scoprendo tutte le loro 9 parole', () {
      final g = _tavolo(6);
      g.deal();
      expect(g.intent('p0', 'indizio', {'parola': 'tutto', 'numero': 8}),
          isNull);
      expect(g.tentativiRimasti, 9);
      var guard = 0;
      while (g.rimasteDi(codenamesBlu) > 0 && guard++ < 20) {
        final i = _carta(g, codenamesBlu);
        expect(g.intent('p1', 'scegli', {'indice': i}), isNull);
      }
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], codenamesBlu);
      expect('${res['motivo']}', contains('Blu'));
      expect(g.rimasteDi(codenamesBlu), 0);
      expect(g.rimasteDi(codenamesRosso), 8);
      expect((g.publicView()['chiave'] as List).length, 25);
    });

    test('i rossi vincono scoprendo tutte le loro 8 parole', () {
      final g = _tavolo(6);
      g.deal();
      _passaAiRossi(g);
      // Con 6 giocatori i rossi sono p3 (capitano), p4 e p5.
      expect(g.intent('p3', 'indizio', {'parola': 'frutta', 'numero': 7}),
          isNull);
      expect(g.tentativiRimasti, 8);
      var guard = 0;
      while (g.rimasteDi(codenamesRosso) > 0 && guard++ < 20) {
        final i = _carta(g, codenamesRosso);
        expect(g.intent('p4', 'scegli', {'indice': i}), isNull);
      }
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], codenamesRosso);
      expect('${res['motivo']}', contains('Rosso'));
      expect(g.rimasteDi(codenamesRosso), 0);
    });

    test('regalando l\'ultima carta avversaria si fa vincere l\'avversario', () {
      final g = _tavolo(6);
      g.deal();
      // Otto carte blu su nove: ne resta una sola.
      for (var k = 0; k < 8; k++) {
        g.scoperte[_carta(g, codenamesBlu)] = true;
      }
      expect(g.rimasteDi(codenamesBlu), 1);
      _passaAiRossi(g);
      expect(g.intent('p3', 'indizio', {'parola': 'rosso', 'numero': 3}),
          isNull);
      final ultimaBlu = _carta(g, codenamesBlu);
      expect(g.intent('p4', 'scegli', {'indice': ultimaBlu}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map;
      expect(res['vincitore'], codenamesBlu);
      expect('${res['motivo']}', contains('Blu'));
    });
  });

  group('Codenames — segretezza', () {
    test('la chiave sta solo nelle viste dei due capitani', () {
      final g = _tavolo(6);
      g.deal();
      final capBlu = g.privateView('p0');
      final capRosso = g.privateView('p3');
      final agente = g.privateView('p1');
      final agenteRosso = g.privateView('p4');

      expect(capBlu['ruolo'], 'capitano');
      expect((capBlu['chiave'] as List).length, 25);
      expect((capRosso['chiave'] as List).length, 25);
      expect(capBlu['chiave'], g.chiave.toList());

      expect(agente['squadra'], codenamesBlu);
      expect(agente['ruolo'], 'agente');
      expect(agente.containsKey('chiave'), isFalse);
      expect(agenteRosso.containsKey('chiave'), isFalse);

      // Sul filo: la chiave compare una volta sola nella vista del capitano,
      // mai in quella dell'agente.
      // (il marcatore include i due punti: "chiave" è anche una parola del
      // mazzo, e come valore non conta).
      expect('"chiave":'.allMatches(jsonEncode(g.viewFor('p0'))).length, 1);
      expect('"chiave":'.allMatches(jsonEncode(g.viewFor('p1'))).length, 0);
      expect('"chiave":'.allMatches(jsonEncode(g.viewFor('p4'))).length, 0);
    });

    test('la vista pubblica non rivela il colore delle carte coperte', () {
      final g = _tavolo(6);
      g.deal();
      var pub = jsonEncode(g.publicView());
      expect(pub.contains('"chiave":'), isFalse);
      expect(pub.contains(codenamesAssassino), isFalse);
      expect('"colore"'.allMatches(pub).length, 0);

      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 3});
      final i = _carta(g, codenamesNeutro);
      g.intent('p1', 'scegli', {'indice': i});
      pub = jsonEncode(g.publicView());
      // Un solo colore pubblico: quello della carta scoperta.
      expect('"colore"'.allMatches(pub).length, 1);
      expect(pub.contains(codenamesAssassino), isFalse);

      final griglia = g.publicView()['griglia'] as List;
      expect(griglia.length, 25);
      for (var k = 0; k < 25; k++) {
        final carta = griglia[k] as Map;
        expect(carta['parola'], isA<String>());
        expect(carta['scoperta'], isA<bool>());
        final scoperta = carta['scoperta'] == true;
        if (scoperta) {
          expect(carta['colore'], g.chiave[k]);
        } else {
          expect(carta.containsKey('colore'), isFalse,
              reason: 'carta $k coperta ma con colore');
        }
      }
      // La vista dell'agente non aggiunge nulla: solo la sua squadra.
      final agente = jsonEncode(g.viewFor('p2'));
      expect(agente.contains('"chiave":'), isFalse);
      expect(agente.contains(codenamesAssassino), isFalse);
    });

    test('a partita finita la chiave diventa pubblica', () {
      final g = _tavolo(6);
      g.deal();
      g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 3});
      final i = g.chiave.indexOf(codenamesAssassino);
      g.intent('p1', 'scegli', {'indice': i});
      final pub = g.publicView();
      expect(pub['chiave'], g.chiave.toList());
      final griglia = pub['griglia'] as List;
      for (var k = 0; k < 25; k++) {
        expect((griglia[k] as Map)['colore'], g.chiave[k]);
      }
    });
  });

  group('Codenames — regole in app', () {
    test('il tutoriale è in italiano e cita le regole chiave', () {
      expect(codenamesRules, contains('# Codenames'));
      expect(codenamesRules, contains('## Come si gioca'));
      expect(codenamesRules, contains('9 parole'));
      expect(codenamesRules, contains('assassino'));
      expect(codenamesRules, contains('numero + 1'));
    });
  });

  group('Codenames — capitani spariti e indizi ostili', () {
    test('se il capitano di turno sparisce, un compagno prende il suo posto', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.squadraAttiva, codenamesBlu);
      expect(g.capitani[codenamesBlu], 'p0');
      g.eliminate('p0');
      // Il capitano è passato a p1, che ora vede la chiave e può dare l'indizio.
      expect(g.capitani[codenamesBlu], 'p1');
      expect(g.ruolo['p1'], 'capitano');
      expect(g.ruolo['p0'], 'agente');
      expect(g.publicView()['capitani'], <String, String?>{
        codenamesBlu: 'p1',
        codenamesRosso: 'p2',
      });
      expect(g.privateView('p1')['chiave'], g.chiave.toList());
      expect(g.intent('p0', 'indizio', {'parola': 'animale', 'numero': 1}),
          'Sei fuori dalla partita');
      expect(g.intent('p1', 'indizio', {'parola': 'animale', 'numero': 1}),
          isNull);
      expect(g.sub, 'indovinare');
    });

    test('se la squadra di turno resta senza giocatori, passa la mano', () {
      final g = _tavolo(4);
      g.deal();
      g.eliminate('p0'); // i blu passano a p1
      expect(g.capitani[codenamesBlu], 'p1');
      g.eliminate('p1'); // nessun blu vivo: turno ai rossi
      expect(g.squadraAttiva, codenamesRosso);
      expect(g.sub, 'turno');
      expect(g.capitani[codenamesRosso], 'p2');
      expect(g.intent('p2', 'indizio', {'parola': 'frutta', 'numero': 1}), isNull);
      expect(g.sub, 'indovinare');
    });

    test('il capitano eliminato non riceve più la chiave', () {
      final g = _tavolo(6);
      g.deal();
      // p3 è il capitano dei rossi.
      expect(g.capitani[codenamesRosso], 'p3');
      g.eliminate('p3');
      expect(g.capitani[codenamesRosso], 'p4');
      expect(g.privateView('p3')['ruolo'], 'agente');
      expect(g.privateView('p3').containsKey('chiave'), isFalse);
      expect((g.privateView('p4')['chiave'] as List).length, 25);
    });

    test('la parola dell\'indizio è limitata a 40 caratteri', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.intent('p0', 'indizio', {'parola': 'x' * 100000, 'numero': 1}),
          'La parola dell\'indizio è troppo lunga (massimo 40 caratteri)');
      expect(g.indizioParola, isNull);
      expect(g.sub, 'turno');
      expect(g.intent('p0', 'indizio', {'parola': 'x' * 40, 'numero': 1}), isNull);
      expect(g.sub, 'indovinare');
    });

    test('il numero dell\'indizio non supera le carte rimaste', () {
      final g = _tavolo(4);
      g.deal();
      expect(g.rimasteDi(codenamesBlu), 9);
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': 1000000}),
          'Il numero non può superare le carte che restano alla tua squadra '
          '(massimo 9)');
      expect(g.indizioParola, isNull);
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': 9}), isNull);

      // I rossi hanno 8 carte: il loro tetto è più basso.
      final g2 = _tavolo(4);
      g2.deal();
      _passaAiRossi(g2);
      expect(g2.rimasteDi(codenamesRosso), 8);
      expect(g2.intent('p2', 'indizio', {'parola': 'casa', 'numero': 9}),
          'Il numero non può superare le carte che restano alla tua squadra '
          '(massimo 8)');
      expect(g2.intent('p2', 'indizio', {'parola': 'casa', 'numero': 8}), isNull);
    });

    test('numeri non finiti o non interi non fanno esplodere intent', () {
      final g = _tavolo(4);
      g.deal();
      for (final cattivo in <dynamic>[
        double.infinity,
        double.negativeInfinity,
        double.nan,
        2.7,
        'Infinity',
      ]) {
        expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': cattivo}),
            'Numero non valido',
            reason: 'numero $cattivo');
      }
      expect(g.sub, 'turno');
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': 2}), isNull);
      for (final cattivo in <dynamic>[double.infinity, double.nan, 2.7]) {
        expect(g.intent('p1', 'scegli', {'indice': cattivo}), 'Carta non valida',
            reason: 'indice $cattivo');
      }
      expect(g.scoperte.where((s) => s).isEmpty, isTrue);
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': 2.0}),
          'L\'indizio è già stato dato');
    });

    test('un posto eliminato non dà indizi, non indovina e non si ferma', () {
      final g = _tavolo(4);
      g.deal();
      g.eliminate('p1');
      expect(g.intent('p1', 'indizio', {'parola': 'casa', 'numero': 1}),
          'Sei fuori dalla partita');
      // Un posto sconosciuto resta un giocatore non valido.
      expect(g.intent('p9', 'indizio', {'parola': 'casa', 'numero': 1}),
          'Giocatore non valido');
      expect(g.intent('p0', 'indizio', {'parola': 'casa', 'numero': 1}), isNull);
      expect(g.intent('p1', 'scegli', {'indice': _coperta(g)}),
          'Sei fuori dalla partita');
      expect(g.intent('p1', 'ferma'), 'Sei fuori dalla partita');
      expect(g.intent('p9', 'ferma'), 'Giocatore non valido');
      expect(g.sub, 'indovinare');
    });
  });
}
