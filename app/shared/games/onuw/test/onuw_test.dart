import 'dart:convert';
import 'dart:math';

import 'package:game_onuw/onuw.dart';
import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

OnuwGame _table(int n, {int seed = 7}) {
  final g = OnuwGame(seats: [], rng: Random(seed));
  for (var i = 0; i < n; i++) {
    g.addPlayer('p$i', 'Gioc$i');
  }
  return g;
}

/// Un tavolo di [n] giocatori in cui tutti i [ruoli] indicati sono fra i seat
/// (e non al centro). Il seme viene cercato in modo deterministico: il mazzo
/// ormai si mescola prima di tagliare, quindi un ruolo può finire al centro.
OnuwGame _tavoloCon(int n, List<String> ruoli) {
  for (var seed = 1; seed <= 500; seed++) {
    final g = _table(n, seed: seed)..deal();
    final conta = <String, int>{};
    for (final r in g.carte.values) {
      conta[r] = (conta[r] ?? 0) + 1;
    }
    // I ruoli ripetuti nella richiesta vogliono più copie sui seat.
    final serve = <String, int>{};
    for (final r in ruoli) {
      serve[r] = (serve[r] ?? 0) + 1;
    }
    if (serve.entries.every((e) => (conta[e.key] ?? 0) >= e.value)) return g;
  }
  fail('nessun seme con $ruoli fra i seat di un tavolo da $n');
}

/// Il giocatore che ha [ruolo] (il primo, in ordine di posto).
String _chi(OnuwGame g, String ruolo) =>
    g.seats.firstWhere((s) => g.carte[s.id] == ruolo).id;

List<String> _chiTutti(OnuwGame g, String ruolo) => g.seats
    .where((s) => g.carte[s.id] == ruolo)
    .map((s) => s.id)
    .toList(growable: false);

List<String> _altri(OnuwGame g, String id) => g.seats
    .where((s) => s.id != id)
    .map((s) => s.id)
    .toList(growable: false);

/// Gioca tutta la notte: il veggente guarda al centro, il ladro e il
/// disturbatore non scambiano (salvo richiesta), l'ubriaco scambia col centro.
void _notte(OnuwGame g,
    {String? ladroCon, bool disturba = false, bool guardaCentro = true}) {
  var guard = 0;
  while (g.sub == 'notte' && guard++ < 60) {
    final passo = g.passo;
    final chi = g.attori().toList(growable: false);
    for (final id in chi) {
      switch (passo) {
        case 'lupi':
          break;
        case 'veggente':
          final altri = _altri(g, id);
          g.intent(
              id,
              'guarda',
              guardaCentro
                  ? {'centro': true}
                  : {'bersaglio': altri.first});
          break;
        case 'ladro':
          if (ladroCon != null) g.intent(id, 'scambia', {'bersaglio': ladroCon});
          break;
        case 'disturbatore':
          if (disturba) {
            final altri = _altri(g, id);
            g.intent(id, 'scambia', {'a': altri[0], 'b': altri[1]});
          }
          break;
        case 'ubriaco':
          g.intent(id, 'scambia', {'centro': true});
          break;
      }
    }
    for (final id in chi) {
      g.intent(id, 'fatto');
    }
  }
}

/// Porta la partita al voto: tutti chiedono il voto subito.
void _alVoto(OnuwGame g) {
  for (final s in g.seats) {
    g.intent(s.id, 'vota_ora');
  }
}

/// Tutti votano [bersaglio].
void _votanoTutti(OnuwGame g, String bersaglio) {
  for (final s in g.seats) {
    g.intent(s.id, 'voto', {'bersaglio': bersaglio});
  }
}

void main() {
  group('ONUW — distribuzione', () {
    test('in 3 il mazzo è lupo, lupo, veggente e tre villici', () {
      final g = _table(3);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub, 'notte');
      expect(OnuwGame.mazzoPer(3),
          ['lupo', 'lupo', 'veggente', 'villico', 'villico', 'villico']);
      expect(g.centro.length, OnuwGame.carteCentro);
      expect(g.carte.length + g.centro.length, 6);
      final inGioco = [...g.carte.values, ...g.centro]..sort();
      expect(inGioco, [...OnuwGame.mazzoPer(3)]..sort());
      // I passi sono solo quelli dei ruoli finiti sui seat.
      expect(g.passi, [
        for (final p in OnuwGame.ordineNotte)
          if (g.carte.values.contains(OnuwGame.ruoloDelPasso[p])) p,
      ]);
    });

    test('i ruoli in gioco sono sempre quelli di mazzoPer', () {
      for (final n in [4, 5, 6]) {
        final g = _table(n)..deal();
        final inGioco = [...g.carte.values, ...g.centro]..sort();
        expect(inGioco, [...OnuwGame.mazzoPer(n)]..sort(),
            reason: '$n giocatori');
        expect(g.passi, [
          for (final p in OnuwGame.ordineNotte)
            if (g.carte.values.contains(OnuwGame.ruoloDelPasso[p])) p,
        ], reason: '$n giocatori');
        expect(g.centro.length, OnuwGame.carteCentro);
      }
      // A 6 giocatori i quattro ruoli speciali stanno tutti nel mazzo.
      expect(OnuwGame.mazzoPer(6).toSet(),
          {'lupo', 'veggente', 'ladro', 'disturbatore', 'ubriaco', 'villico'});
    });

    test('da 7 a 10 i villici riempiono il mazzo e il centro resta di 3', () {
      for (final n in [7, 8, 9, 10]) {
        final g = _table(n)..deal();
        expect(g.seats.length, n);
        expect(g.centro.length, OnuwGame.carteCentro, reason: '$n giocatori');
        expect(g.carte.length + g.centro.length, n + 3);
        expect([...g.carte.values, ...g.centro]..sort(),
            [...OnuwGame.mazzoPer(n)]..sort(),
            reason: '$n giocatori');
        expect(
            [...g.carte.values, ...g.centro].where((r) => r == 'lupo').length,
            2,
            reason: '$n giocatori');
        expect(
            [...g.carte.values, ...g.centro].where((r) => r == 'villico').length,
            n + 3 - 6,
            reason: '$n giocatori');
        expect(g.passi.every(OnuwGame.ordineNotte.contains), isTrue);
      }
    });

    test('il mazzo si mescola prima di tagliare: il centro non è di villici', () {
      for (var n = 3; n <= 10; n++) {
        final atteso = [...OnuwGame.mazzoPer(n)]..sort();
        var centriConRuoli = 0;
        for (var seed = 1; seed <= 60; seed++) {
          final g = _table(n, seed: seed)..deal();
          expect([...g.carte.values, ...g.centro]..sort(), atteso,
              reason: '$n giocatori, seme $seed');
          expect(g.centro.length, 3, reason: '$n giocatori, seme $seed');
          if (!g.centro.every((r) => r == 'villico')) centriConRuoli++;
        }
        expect(centriConRuoli, greaterThan(0),
            reason: 'con $n giocatori il centro deve poter avere ruoli veri');
      }
    });

    test('nessuno può agire prima dell\'inizio', () {
      final g = _table(4);
      expect(g.intent('p0', 'fatto'), 'La partita non è ancora iniziata');
      expect(g.intent('p0', 'vota_ora'), 'La partita non è ancora iniziata');
    });

    test('deal() si può ripetere: la rivincita azzera tutto', () {
      final g = _tavoloCon(4, ['lupo', 'veggente', 'ladro']);
      _notte(g);
      _alVoto(g);
      _votanoTutti(g, _chi(g, 'lupo'));
      expect(g.phase, PartyPhase.over);
      expect(g.result, isNotNull);

      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.sub == 'notte' || g.sub == 'giorno', isTrue);
      expect(g.result, isNull);
      expect(g.voti, isEmpty);
      expect(g.fatti, isEmpty);
      expect(g.agiti, isEmpty);
      expect(g.timeLeft, const Duration(seconds: OnuwGame.durataGiorno));
      expect(g.notteLeft, const Duration(seconds: OnuwGame.durataPasso));
      expect(g.publicView()['result'], isNull);
    });
  });

  group('ONUW — la notte', () {
    test('i passi si giocano sempre nello stesso ordine', () {
      final g =
          _tavoloCon(6, ['lupo', 'veggente', 'ladro', 'disturbatore', 'ubriaco']);
      expect(g.passi, OnuwGame.ordineNotte);
      final visti = <String>[];
      var guard = 0;
      while (g.sub == 'notte' && guard++ < 40) {
        final passo = g.passo!;
        if (visti.isEmpty || visti.last != passo) visti.add(passo);
        final chi = g.attori().toList(growable: false);
        if (passo == 'veggente') {
          g.intent(chi.first, 'guarda', {'centro': true});
        }
        if (passo == 'ubriaco') {
          g.intent(chi.first, 'scambia', {'centro': true});
        }
        for (final id in chi) {
          expect(g.intent(id, 'fatto'), isNull);
        }
      }
      expect(visti, ['lupi', 'veggente', 'ladro', 'disturbatore', 'ubriaco']);
      expect(g.sub, 'giorno');
    });

    test('chi non ha il ruolo attivo non può confermare né agire', () {
      final g = _tavoloCon(7, ['villico', 'lupo']);
      final villico = _chi(g, 'villico');
      final lupo = _chi(g, 'lupo');
      expect(g.intent(villico, 'fatto'), 'Non tocca a te');
      expect(g.intent(villico, 'guarda'), 'Solo il veggente può guardare');
      expect(g.intent(villico, 'scambia', {'bersaglio': lupo}),
          'Non puoi scambiare carte');
      expect(g.privateView(villico)['tocca'], isFalse);
    });

    test('i lupi vedono il complice e devono confermare entrambi', () {
      final g = _tavoloCon(4, ['lupo', 'lupo', 'veggente']);
      final lupi = _chiTutti(g, 'lupo');
      expect(lupi.length, 2);
      expect(g.privateView(lupi[0])['complice'], lupi[1]);
      expect(g.privateView(lupi[1])['complice'], lupi[0]);
      expect(g.privateView(lupi[0])['tocca'], isTrue);

      expect(g.intent(lupi[0], 'fatto'), isNull);
      expect(g.passo, 'lupi', reason: 'manca il secondo lupo');
      expect(g.privateView(lupi[1])['tocca'], isTrue);
      expect(g.intent(lupi[1], 'fatto'), isNull);
      expect(g.passo, 'veggente');
    });

    test('il veggente guarda un giocatore e il risultato è solo suo', () {
      final g = _tavoloCon(4, ['lupo', 'lupo', 'veggente']);
      for (final id in _chiTutti(g, 'lupo')) {
        g.intent(id, 'fatto');
      }
      final veg = _chi(g, 'veggente');
      final bersaglio = _chi(g, 'lupo');
      expect(g.privateView(veg)['tocca'], isTrue);
      // prima del suo passo non può guardare: qui il passo è il suo
      expect(g.intent(veg, 'guarda', {'bersaglio': bersaglio}), isNull);
      final visto = g.privateView(veg)['visto'] as Map;
      expect(visto['giocatore'], bersaglio);
      expect(visto['carta'], 'lupo');
      // non può guardare due volte
      expect(g.intent(veg, 'guarda', {'bersaglio': bersaglio}),
          'Hai già guardato');
      expect(g.intent(veg, 'fatto'), isNull);
      // nessun altro ha visto nulla
      for (final s in g.seats) {
        if (s.id == veg) continue;
        expect(g.privateView(s.id).containsKey('visto'), isFalse);
      }
    });

    test('il veggente può guardare due carte del centro', () {
      final g = _tavoloCon(3, ['veggente']);
      for (final id in _chiTutti(g, 'lupo')) {
        g.intent(id, 'fatto');
      }
      final veg = _chi(g, 'veggente');
      expect(g.intent(veg, 'guarda', {'centro': true}), isNull);
      final visto = g.privateView(veg)['visto'] as Map;
      expect(visto['centro'], [g.centro[0], g.centro[1]]);
      expect((visto['centro'] as List).length, 2);
    });

    test('il veggente non può guardare durante il passo dei lupi', () {
      final g = _tavoloCon(4, ['lupo', 'veggente']);
      final veg = _chi(g, 'veggente');
      expect(g.intent(veg, 'guarda', {'centro': true}),
          'Non è il tuo momento: aspetta il tuo turno');
    });

    test('il ladro scambia la sua carta e guarda quella nuova', () {
      final g = _tavoloCon(4, ['lupo', 'veggente', 'ladro']);
      _notte(g); // notte intera senza scambi: si arriva al giorno
      expect(g.sub, 'giorno');

      final h = _tavoloCon(4, ['ladro', 'lupo']);
      final ladro = _chi(h, 'ladro');
      final lupo = _chi(h, 'lupo');
      _notte(h, ladroCon: lupo);

      expect(h.carte[ladro], 'lupo', reason: 'il ladro ha preso la carta lupo');
      expect(h.carte[lupo], 'ladro');
      expect(h.partenza[ladro], 'ladro');
      // il ladro sa di essere diventato lupo, il lupo no
      expect(h.privateView(ladro)['ruolo'], 'lupo');
      expect(h.privateView(lupo)['ruolo'], 'lupo');
    });

    test('il ladro non può scambiare con se stesso né con un posto vuoto', () {
      final g = _tavoloCon(4, ['veggente', 'ladro']);
      for (final id in _chiTutti(g, 'lupo')) {
        g.intent(id, 'fatto');
      }
      g.intent(_chi(g, 'veggente'), 'guarda', {'centro': true});
      g.intent(_chi(g, 'veggente'), 'fatto');
      expect(g.passo, 'ladro');
      final ladro = _chi(g, 'ladro');
      expect(g.intent(ladro, 'scambia', {'bersaglio': ladro}),
          'Non puoi scambiare con te stesso');
      expect(g.intent(ladro, 'scambia', {'bersaglio': 'nessuno'}),
          'Bersaglio non valido');
      expect(g.intent(ladro, 'scambia', {}), 'Scegli con chi scambiare');
    });

    test('il disturbatore scambia due carte altrui senza guardarle', () {
      final g = _tavoloCon(5, ['disturbatore']);
      final dis = _chi(g, 'disturbatore');
      final altri = _altri(g, dis);
      final a = altri[0];
      final b = altri[1];
      final primaA = g.carte[a];
      final primaB = g.carte[b];
      _notte(g, disturba: true);
      expect(g.sub, 'giorno');
      expect(g.carte[a], primaB);
      expect(g.carte[b], primaA);
      expect(g.privateView(dis).containsKey('visto'), isFalse);
      expect(g.privateView(a)['ruolo'], primaA,
          reason: 'chi viene scambiato non se ne accorge');
      expect(g.privateView(b)['ruolo'], primaB);
    });

    test('il disturbatore non può toccare se stesso', () {
      final g = _tavoloCon(
          5, ['lupo', 'veggente', 'ladro', 'disturbatore']);
      for (final id in _chiTutti(g, 'lupo')) {
        g.intent(id, 'fatto');
      }
      g.intent(_chi(g, 'veggente'), 'guarda', {'centro': true});
      g.intent(_chi(g, 'veggente'), 'fatto');
      g.intent(_chi(g, 'ladro'), 'fatto');
      expect(g.passo, 'disturbatore');
      final dis = _chi(g, 'disturbatore');
      final altro = _altri(g, dis);
      expect(g.intent(dis, 'scambia', {'a': dis, 'b': altro.first}),
          'Devi scambiare due carte altrui');
      expect(g.intent(dis, 'scambia', {'a': altro[0], 'b': altro[0]}),
          'Devi scegliere due giocatori diversi');
      expect(g.intent(dis, 'scambia', {'a': altro[0], 'b': altro[1]}), isNull);
      expect(g.intent(dis, 'scambia', {'a': altro[0], 'b': altro[1]}),
          'Hai già scambiato');
    });

    test('l\'ubriaco scambia con il centro e non sa più che carta ha', () {
      final g = _tavoloCon(6, ['ubriaco']);
      final ub = _chi(g, 'ubriaco');
      final centroPrima = g.centro.toList();
      _notte(g);
      expect(g.sub, 'giorno');
      expect(centroPrima, contains(g.carte[ub]),
          reason: 'la carta dell\'ubriaco è finita al centro');
      expect(g.partenza[ub], 'ubriaco');
      expect(g.privateView(ub)['ruolo'], isNull);
      // il centro ha una carta in meno di prima e una in più
      expect(g.centro.length, 3);
      expect(g.centro.where((r) => r == 'ubriaco').length, 1);
    });

    test('l\'ubriaco deve scambiare con il centro', () {
      final g = _tavoloCon(
          6, ['lupo', 'veggente', 'ladro', 'disturbatore', 'ubriaco']);
      for (final id in _chiTutti(g, 'lupo')) {
        g.intent(id, 'fatto');
      }
      g.intent(_chi(g, 'veggente'), 'guarda', {'centro': true});
      g.intent(_chi(g, 'veggente'), 'fatto');
      g.intent(_chi(g, 'ladro'), 'fatto');
      g.intent(_chi(g, 'disturbatore'), 'fatto');
      expect(g.passo, 'ubriaco');
      final ub = _chi(g, 'ubriaco');
      expect(g.intent(ub, 'scambia', {'bersaglio': 'p0'}),
          'L\'ubriaco scambia solo con il centro');
      expect(g.intent(ub, 'scambia'), 'L\'ubriaco scambia solo con il centro');
    });

    test('un passo senza ruolo in gioco viene saltato', () {
      final g = _tavoloCon(3, ['lupo', 'lupo', 'veggente']);
      expect(g.passi, ['lupi', 'veggente']);
      _notte(g);
      expect(g.sub, 'giorno');
      expect(g.publicView()['passiTotale'], 2);
      expect(g.publicView()['passo'], isNull);

      // Con il ladro al centro il suo passo non si gioca.
      OnuwGame? conLadroAlCentro;
      for (var seed = 1; seed <= 200 && conLadroAlCentro == null; seed++) {
        final q = _table(4, seed: seed)..deal();
        if (q.centro.contains('ladro')) conLadroAlCentro = q;
      }
      expect(conLadroAlCentro, isNotNull);
      expect(conLadroAlCentro!.passi, isNot(contains('ladro')));
    });

    test('la notte scade da sola: chi non conferma non blocca il tavolo', () {
      final g = _tavoloCon(3, ['lupo', 'lupo', 'veggente']);
      for (final id in _chiTutti(g, 'lupo')) {
        expect(g.intent(id, 'fatto'), isNull);
      }
      expect(g.passo, 'veggente');
      final veg = _chi(g, 'veggente');
      // Il veggente agisce ma non manda mai 'fatto'.
      expect(g.intent(veg, 'guarda', {'centro': true}), isNull);
      expect(g.sub, 'notte');
      expect(g.publicView()['inAttesa'], 1);
      g.tick(Duration(seconds: OnuwGame.durataPasso - 1));
      expect(g.sub, 'notte', reason: 'la scadenza non è ancora arrivata');
      g.tick(const Duration(seconds: 1));
      expect(g.sub, 'giorno');
      expect(g.passo, isNull);
      // Quello che il veggente ha visto resta suo.
      expect(g.privateView(veg)['visto'], isNotNull);
    });

    test('di notte il tick consuma il passo, non il tempo del giorno', () {
      final g = _tavoloCon(4, ['lupo', 'veggente', 'ladro']);
      expect(g.sub, 'notte');
      expect(g.passo, 'lupi');
      g.tick(const Duration(seconds: 10));
      expect(g.passo, 'lupi');
      expect(g.notteLeft,
          Duration(seconds: OnuwGame.durataPasso - 10));
      expect(g.timeLeft, const Duration(seconds: OnuwGame.durataGiorno));
      // Un colpo di testo lungo attraversa più passi fino al giorno.
      g.tick(Duration(seconds: OnuwGame.durataPasso * 4));
      expect(g.sub, 'giorno');
      expect(g.timeLeft, const Duration(seconds: OnuwGame.durataGiorno));
      g.tick(const Duration(seconds: 1));
      expect(g.timeLeft,
          const Duration(seconds: OnuwGame.durataGiorno - 1));
    });
  });

  group('ONUW — giorno e voto', () {
    test('il giorno parte con 300 secondi e conta alla rovescia', () {
      final g = _table(4)..deal();
      _notte(g);
      expect(g.sub, 'giorno');
      expect(g.publicView()['tempo'], 300);
      expect(g.publicView()['durataGiorno'], 300);
      g.tick(const Duration(seconds: 1));
      expect(g.publicView()['tempo'], 299);
      g.tick(const Duration(seconds: 10));
      expect(g.publicView()['tempo'], 289);
    });

    test('quando il tempo finisce si va al voto', () {
      final g = _table(4)..deal();
      _notte(g);
      g.tick(const Duration(seconds: 299));
      expect(g.sub, 'giorno');
      g.tick(const Duration(seconds: 1));
      expect(g.sub, 'voto');
      expect(g.phaseName, 'voto');
      expect(g.phase, PartyPhase.playing);
    });

    test('se tutti chiedono il voto si va al voto subito', () {
      final g = _table(4)..deal();
      _notte(g);
      for (final s in g.seats.take(3)) {
        expect(g.intent(s.id, 'vota_ora'), isNull);
        expect(g.sub, 'giorno');
      }
      expect(g.intent('p3', 'vota_ora'), isNull);
      expect(g.sub, 'voto');
      expect(g.publicView()['votaOra'], hasLength(4));
    });

    test('vota_ora e voto non si possono giocare fuori tempo', () {
      final g = _table(4)..deal();
      if (g.sub == 'giorno') {
        // Con un mazzo senza ruoli sui seat la notte è già finita.
        expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}),
            'Non è il momento di votare');
      } else {
        expect(g.intent('p0', 'vota_ora'), 'Non è il momento di votare');
        _notte(g);
        expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}),
            'Non è il momento di votare');
      }
      g.intent('p0', 'vota_ora');
      _alVoto(g);
      expect(g.sub, 'voto');
      expect(g.intent('p0', 'vota_ora'), 'Si sta già votando');
    });

    test('un voto non valido viene rifiutato', () {
      final g = _table(4)..deal();
      _notte(g);
      _alVoto(g);
      expect(g.intent('p0', 'voto', {'bersaglio': 'p9'}), 'Bersaglio non valido');
      expect(g.intent('p0', 'voto'), 'Scegli chi votare');
      expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}), isNull);
      expect(g.intent('p0', 'voto', {'bersaglio': 'p2'}), 'Hai già votato');
    });

    test('il più votato è un lupo: vince il villaggio', () {
      final g = _tavoloCon(5, ['lupo']);
      final lupo = _chi(g, 'lupo');
      _notte(g);
      _alVoto(g);
      _votanoTutti(g, lupo);
      expect(g.phase, PartyPhase.over);
      expect(g.sub, 'over');
      expect(g.phaseName, 'over');
      final res = g.publicView()['result'] as Map<String, dynamic>;
      expect(res['vittima'], lupo);
      expect(res['ruolo'], 'lupo');
      expect(res['vincitore'], 'villaggio');
      final rivelo = res['rivelo'] as List;
      expect(rivelo.length, 5);
      for (final r in rivelo) {
        final m = r as Map;
        expect(m['ruolo'], g.carte['${m['seat']}']);
        expect(m['nome'], g.seat('${m['seat']}')!.name);
      }
    });

    test('se non viene eliminato nessun lupo vincono i lupi', () {
      final g = _tavoloCon(7, ['villico', 'lupo']);
      final villico = _chi(g, 'villico');
      _notte(g);
      _alVoto(g);
      _votanoTutti(g, villico);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map<String, dynamic>;
      expect(res['vittima'], villico);
      expect(res['ruolo'], 'villico');
      expect(res['vincitore'], 'lupi');
    });

    test('in parità non viene eliminato nessuno e vincono i lupi', () {
      final g = _tavoloCon(4, ['lupo']);
      _notte(g);
      _alVoto(g);
      final lupo = _chi(g, 'lupo');
      expect(g.intent('p0', 'voto', {'bersaglio': lupo}), isNull);
      expect(g.intent('p1', 'voto', {'bersaglio': lupo}), isNull);
      expect(g.intent('p2', 'voto', {'bersaglio': 'p3'}), isNull);
      expect(g.phase, PartyPhase.playing);
      expect(g.intent('p3', 'voto', {'bersaglio': 'p3'}), isNull);
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map<String, dynamic>;
      expect(res['vittima'], 'nessuno');
      expect(res['ruolo'], 'nessuno');
      expect(res['vincitore'], 'lupi');
    });

    test('se tutti si astengono non viene eliminato nessuno', () {
      final g = _table(4)..deal();
      _notte(g);
      _alVoto(g);
      _votanoTutti(g, 'nessuno');
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map<String, dynamic>;
      expect(res['vittima'], 'nessuno');
      expect(res['vincitore'], 'lupi');
      expect(res['astenuti'], 4);
    });

    test('l\'astensione non batte i voti veri', () {
      final g = _tavoloCon(4, ['lupo']);
      final lupo = _chi(g, 'lupo');
      _notte(g);
      _alVoto(g);
      g.intent('p0', 'voto', {'bersaglio': lupo});
      g.intent('p1', 'voto', {'bersaglio': lupo});
      g.intent('p2', 'voto', {'bersaglio': 'nessuno'});
      g.intent('p3', 'voto', {'bersaglio': 'nessuno'});
      expect(g.phase, PartyPhase.over);
      final res = g.publicView()['result'] as Map<String, dynamic>;
      expect(res['vittima'], lupo);
      expect(res['vincitore'], 'villaggio');
      expect(res['astenuti'], 2);
    });

    test('a partita finita non si accetta più nulla', () {
      final g = _tavoloCon(4, ['lupo']);
      _notte(g);
      _alVoto(g);
      _votanoTutti(g, _chi(g, 'lupo'));
      expect(g.intent('p0', 'voto', {'bersaglio': 'p1'}), 'La partita è finita');
      expect(g.intent('p0', 'fatto'), 'La partita è finita');
    });

    test('un\'azione sconosciuta risponde in italiano', () {
      final g = _table(4)..deal();
      expect(g.intent('p0', 'balla'), 'Azione sconosciuta');
    });
  });

  group('ONUW — segretezza', () {
    test('nessuna vista contiene più di un "ruolo" mentre si gioca', () {
      final g = _table(6)..deal();
      for (final s in g.seats) {
        final v = jsonEncode(g.viewFor(s.id));
        expect('"ruolo"'.allMatches(v).length, 1, reason: s.id);
      }
      expect(jsonEncode(g.publicView()).contains('"ruolo"'), isFalse);
      expect(jsonEncode(g.publicView()).contains('"complice"'), isFalse);
    });

    test('il villico non vede il ruolo di nessuno', () {
      final g = _tavoloCon(7, ['villico']);
      final villico = _chi(g, 'villico');
      final v = jsonEncode(g.viewFor(villico));
      for (final r in ['veggente', 'ladro', 'disturbatore', 'ubriaco']) {
        expect(v.contains('"$r"'), isFalse, reason: 'parola $r in vista villico');
      }
      expect(v.contains('"complice"'), isFalse);
      expect(v.contains('"visto"'), isFalse);
    });

    test('solo i lupi hanno il complice', () {
      final g = _tavoloCon(6, ['lupo', 'lupo']);
      final lupi = _chiTutti(g, 'lupo');
      expect(lupi.length, 2);
      for (final s in g.seats) {
        final view = g.privateView(s.id);
        if (lupi.contains(s.id)) {
          expect(view['complice'], isNotNull);
          expect(lupi, contains(view['complice']));
        } else {
          expect(view.containsKey('complice'), isFalse, reason: s.id);
        }
      }
      // Con un solo lupo fra i seat non c'è nessun complice da vedere.
      for (var seed = 1; seed <= 200; seed++) {
        final q = _table(6, seed: seed)..deal();
        final neiSedili = _chiTutti(q, 'lupo');
        if (neiSedili.length != 1) continue;
        expect(q.privateView(neiSedili.first)['complice'], isNull);
        break;
      }
    });

    test('quello che vede il veggente non esce dalla sua vista', () {
      final g = _tavoloCon(5, ['lupo', 'veggente']);
      for (final id in _chiTutti(g, 'lupo')) {
        g.intent(id, 'fatto');
      }
      final veg = _chi(g, 'veggente');
      final bersaglio = _chi(g, 'lupo');
      g.intent(veg, 'guarda', {'bersaglio': bersaglio});
      for (final s in g.seats) {
        final v = jsonEncode(g.viewFor(s.id));
        if (s.id == veg) {
          expect(v.contains(bersaglio), isTrue);
        } else {
          expect(g.privateView(s.id).containsKey('visto'), isFalse);
        }
      }
      expect(jsonEncode(g.publicView()).contains('"visto"'), isFalse);
    });

    test('il centro e le carte altrui non compaiono in nessuna vista', () {
      final g = _table(5)..deal();
      final pub = jsonEncode(g.publicView());
      expect('"ruolo"'.allMatches(pub).length, 0);
      expect(pub.contains('"complice"'), isFalse);
      expect(pub.contains('"visto"'), isFalse);
      expect(pub.contains('"carta"'), isFalse);
      expect(pub.contains('"partenza"'), isFalse);
      // ogni giocatore conosce solo la propria carta
      for (final s in g.seats) {
        expect(g.privateView(s.id)['ruolo'], g.carte[s.id]);
        expect(g.privateView(s.id)['partenza'], g.partenza[s.id]);
      }
    });

    test('il proprio voto è privato', () {
      final g = _table(4)..deal();
      _notte(g);
      _alVoto(g);
      g.intent('p0', 'voto', {'bersaglio': 'p1'});
      final v = jsonEncode(g.viewFor('p0'));
      expect('"mioVoto"'.allMatches(v).length, 1);
      expect(g.privateView('p0')['mioVoto'], 'p1');
      expect(g.privateView('p1').containsKey('mioVoto'), isTrue);
      expect(g.privateView('p1')['mioVoto'], isNull);
      expect(jsonEncode(g.publicView()).contains('"voti"'), isFalse);
      expect(g.publicView()['hannoVotato'], ['p0']);
    });

    test('solo alla fine si scoprono tutte le carte', () {
      final g = _table(5)..deal();
      _notte(g);
      _alVoto(g);
      for (final s in g.seats.take(4)) {
        g.intent(s.id, 'voto', {'bersaglio': 'nessuno'});
      }
      expect(g.publicView()['result'], isNull);
      g.intent('p4', 'voto', {'bersaglio': 'nessuno'});
      final res = g.publicView()['result'] as Map<String, dynamic>;
      final rivelo = res['rivelo'] as List;
      expect(rivelo.length, 5);
      for (final r in rivelo) {
        final m = r as Map;
        expect(m['ruolo'], g.carte['${m['seat']}']);
      }
    });
  });
}
