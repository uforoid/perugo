import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/game_ctx.dart';
import 'package:perudo_lan/games/onuw_view.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'onuw',
  title: 'One Night Ultimate Werewolf',
  tagline: '',
  minPlayers: 3,
  maxPlayers: 10,
  accent: 0xFF283593,
  artAsset: 'assets/games/onuw.png',
  rules: '',
  create: _noGame,
);

const _seats = [
  {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 0},
  {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 0},
  {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': false, 'score': 0},
];

Map<String, dynamic> _view({
  String sub = 'notte',
  String? passo = 'lupi',
  Map<String, dynamic>? me,
  Map<String, dynamic>? pub,
}) =>
    {
      'gameId': 'onuw',
      'phase': sub == 'over' ? 'over' : 'playing',
      'phaseName': sub,
      'you': 'a',
      'seats': _seats,
      'public': {
        'sub': sub,
        'passo': passo,
        'passoNumero': 1,
        'passiTotale': 5,
        'inAttesa': 1,
        'tempo': sub == 'giorno' ? 187 : 0,
        'durataGiorno': 300,
        'votaOra': const ['b'],
        'hannoVotato': const ['b'],
        'players': const [],
        'result': null,
        ...?pub,
      },
      'me': {
        'ruolo': 'lupo',
        'partenza': 'lupo',
        'agito': false,
        'tocca': true,
        ...?me,
      },
    };

GameCtx _ctx(Map<String, dynamic> view,
        {void Function(String n, Map<String, dynamic>? a)? onIntent}) =>
    GameCtx(
      info: _info,
      myId: 'a',
      ownerId: null,
      view: view,
      onIntent: (n, [a]) => onIntent?.call(n, a),
      onStart: () {},
      onRestart: () {},
    );

Future<void> _pump(WidgetTester tester, GameCtx ctx) async {
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: OnuwView(c: ctx))));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('notte: lupo, complice e Fatto', (tester) async {
    final inviati = <String>[];
    await _pump(
        tester,
        _ctx(_view(me: {'complice': 'b'}), onIntent: (n, a) => inviati.add(n)));
    expect(find.text('I lupi si riconoscono'), findsOneWidget);
    expect(find.text('Tocca a te: Lupo'), findsOneWidget);
    expect(find.text('Il tuo complice è Bruno.'), findsOneWidget);
    expect(find.text('Lupo'), findsWidgets);
    await tester.tap(find.text('Fatto'));
    await _settle(tester);
    expect(inviati, ['fatto']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notte: chiudi gli occhi quando non tocca a me',
      (tester) async {
    await _pump(
        tester,
        _ctx(_view(passo: 'veggente', me: {
          'ruolo': 'villico',
          'partenza': 'villico',
          'tocca': false,
        })));
    expect(find.textContaining('Chiudi gli occhi'), findsWidgets);
    expect(find.text('Il veggente guarda una carta'), findsOneWidget);
    expect(find.text('Fatto'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notte: il veggente sceglie un giocatore o il centro',
      (tester) async {
    final inviati = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(passo: 'veggente', me: {
            'ruolo': 'veggente',
            'partenza': 'veggente',
            'tocca': true,
          }),
          onIntent: (n, a) => inviati.add(a),
        ));
    expect(find.text('Chi vuoi guardare?'), findsOneWidget);
    await tester.tap(find.text('Guarda 2 carte al centro'));
    await _settle(tester);
    expect(inviati.single, {'centro': true});
    expect(tester.takeException(), isNull);
  });

  testWidgets('notte: il veggente vede il risultato', (tester) async {
    await _pump(
        tester,
        _ctx(_view(passo: 'veggente', me: {
          'ruolo': 'veggente',
          'partenza': 'veggente',
          'tocca': true,
          'agito': true,
          'visto': {'giocatore': 'b', 'carta': 'lupo'},
        })));
    expect(find.text('Bruno è Lupo.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notte: il disturbatore sceglie due giocatori', (tester) async {
    final inviati = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(passo: 'disturbatore', me: {
            'ruolo': 'disturbatore',
            'partenza': 'disturbatore',
            'tocca': true,
          }),
          onIntent: (n, a) => inviati.add(a),
        ));
    expect(find.text('Scegli due carte altrui da scambiare'), findsOneWidget);
    await tester.tap(find.text('Bruno'));
    await _settle(tester);
    await tester.tap(find.text('Ciro'));
    await _settle(tester);
    await tester.tap(find.text('Scambiali'));
    await _settle(tester);
    expect(inviati.single, {'a': 'b', 'b': 'c'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('notte: l\'ubriaco non sa che carta ha', (tester) async {
    await _pump(
        tester,
        _ctx(_view(passo: 'ubriaco', me: {
          'ruolo': null,
          'partenza': 'ubriaco',
          'tocca': true,
        })));
    expect(find.text('Non sai chi sei'), findsOneWidget);
    expect(find.text('Scambia con il centro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('giorno: conto alla rovescia e voto anticipato', (tester) async {
    final inviati = <String>[];
    await _pump(
        tester,
        _ctx(
          _view(sub: 'giorno', passo: null, me: {'tocca': false}),
          onIntent: (n, a) => inviati.add(n),
        ));
    expect(find.text('03:07'), findsOneWidget);
    expect(find.text('Discutete: chi è un lupo?'), findsOneWidget);
    await tester.tap(find.text('Andiamo al voto'));
    await _settle(tester);
    expect(inviati, ['vota_ora']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('voto: si vota un giocatore o nessuno', (tester) async {
    final inviati = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(sub: 'voto', passo: null, me: {'tocca': false, 'mioVoto': null}),
          onIntent: (n, a) => inviati.add(a),
        ));
    expect(find.text('Scegli chi eliminare. Il più votato viene scoperto.'),
        findsOneWidget);
    await tester.tap(find.text('Bruno'));
    await _settle(tester);
    expect(inviati.single, {'bersaglio': 'b'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('fine: vincitore, rivelo e nuova partita', (tester) async {
    await _pump(
        tester,
        _ctx(_view(
          sub: 'over',
          passo: null,
          me: {'tocca': false},
          pub: {
            'result': {
              'vittima': 'b',
              'ruolo': 'lupo',
              'vincitore': 'villaggio',
              'astenuti': 0,
              'conteggio': [
                {'chi': 'b', 'quanti': 2}
              ],
              'rivelo': [
                {'seat': 'a', 'nome': 'Anna', 'ruolo': 'villico'},
                {'seat': 'b', 'nome': 'Bruno', 'ruolo': 'lupo'},
                {'seat': 'c', 'nome': 'Ciro', 'ruolo': 'veggente'},
              ],
            }
          },
        )));
    await _settle(tester);
    expect(find.text('Vince il villaggio!'), findsOneWidget);
    expect(find.textContaining('Bruno è stato eliminato'), findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
    expect(find.text('Veggente'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
