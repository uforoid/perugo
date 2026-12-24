import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/game_ctx.dart';
import 'package:perudo_lan/games/spyfall_view.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'spyfall',
  title: 'Spyfall',
  tagline: '',
  minPlayers: 4,
  maxPlayers: 8,
  accent: 0xFF00695C,
  artAsset: 'assets/games/spyfall.png',
  rules: '',
  create: _noGame,
);

const _seats = [
  {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 0},
  {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 0},
  {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': false, 'score': 0},
  {'id': 'd', 'name': 'Dina', 'connected': true, 'out': false, 'score': 0},
];

const _luoghi = [
  'Aeroporto', 'Banca', 'Biblioteca', 'Cantiere', 'Casinò', 'Cimitero',
  'Cinema', 'Circo', 'Crociera', 'Fabbrica', 'Hotel', 'Mercato', 'Museo',
  'Ospedale', 'Piscina', 'Prigione', 'Ristorante', 'Scuola', 'Spiaggia',
  'Stazione', 'Teatro', 'Università',
];

Map<String, dynamic> _view({
  String sub = 'turno',
  bool over = false,
  int timeLeft = 300,
  bool spia = false,
  List<String> hannoVotato = const [],
  String? votato,
  bool puoVotare = false,
  Map<String, dynamic>? result,
}) =>
    {
      'gameId': 'spyfall',
      'phase': over ? 'over' : 'playing',
      'phaseName': over ? 'over' : sub,
      'you': 'a',
      'seats': _seats,
      'public': {
        'round': 1,
        'timeLeft': timeLeft,
        'durata': 360,
        'accusatore': sub == 'voto' ? 'b' : null,
        'hannoVotato': hannoVotato.length,
        'devonoVotare': 4,
        'players': [
          for (final s in _seats)
            {
              'id': s['id'],
              'name': s['name'],
              'connected': true,
              'out': false,
              'haVotato': hannoVotato.contains(s['id']),
            }
        ],
        'result': result,
      },
      'me': {
        'ruolo': spia ? 'spia' : 'giocatore',
        'luogo': spia ? null : 'Museo',
        if (spia) 'luoghi': _luoghi,
        'votato': votato,
        'puoAccusare': sub == 'turno',
        'puoVotare': puoVotare,
        'puoIndovinare': spia && (sub == 'turno' || sub == 'voto'),
      },
    };

GameCtx _ctx(Map<String, dynamic> view,
        {void Function(String name, Map<String, dynamic>? args)? onIntent,
        VoidCallback? onRestart}) =>
    GameCtx(
      info: _info,
      myId: 'a',
      ownerId: null,
      view: view,
      onIntent: (name, [args]) => onIntent?.call(name, args),
      onStart: () {},
      onRestart: onRestart ?? () {},
    );

Future<void> _pump(WidgetTester tester, GameCtx ctx) async {
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: SpyfallView(c: ctx))));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('chi non è la spia vede il luogo e può accusare', (tester) async {
    final inviati = <String>[];
    await _pump(tester, _ctx(_view(), onIntent: (n, a) => inviati.add(n)));
    expect(find.text('Il tuo luogo'), findsOneWidget);
    expect(find.text('Museo'), findsOneWidget);
    expect(find.text('0:05:00'), findsNothing);
    expect(find.text('5:00'), findsOneWidget);
    expect(find.text('Anna'), findsWidgets);
    expect(find.text('Accusa'), findsOneWidget);
    await tester.tap(find.text('Accusa'));
    await _settle(tester);
    expect(inviati, ['accusa']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la spia vede SEI LA SPIA e l\'elenco dei luoghi',
      (tester) async {
    await _pump(tester, _ctx(_view(spia: true)));
    expect(find.text('SEI LA SPIA'), findsOneWidget);
    expect(find.text('Museo'), findsOneWidget); // nella lista, non come luogo
    expect(find.text('Il tuo luogo'), findsNothing);
    expect(find.text('Indovina il luogo'), findsOneWidget);
    expect(find.text('Aeroporto'), findsOneWidget);
    expect(find.text('Università'), findsOneWidget);
    expect(find.text('Accusa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la spia sceglie il luogo e conferma', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(_view(spia: true), onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        }));
    await tester.tap(find.text('Aeroporto'));
    await _settle(tester);
    expect(find.text('Sì, è Aeroporto'), findsOneWidget);
    await tester.tap(find.text('Sì, è Aeroporto'));
    await _settle(tester);
    expect(inviati, ['indovina']);
    expect(args.single, {'luogo': 'Aeroporto'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('la riga del voto elenca i giocatori e Nessuno', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(sub: 'voto', puoVotare: true, hannoVotato: const ['b']),
          onIntent: (n, a) {
            inviati.add(n);
            args.add(a);
          },
        ));
    expect(find.text('Votazione aperta: chi è la spia?'), findsOneWidget);
    expect(find.text('Chi è la spia? Tocca un nome'), findsOneWidget);
    expect(find.text('Anna (tu)'), findsOneWidget);
    expect(find.text('Nessuno'), findsOneWidget);
    await tester.tap(find.text('Bruno').last);
    await _settle(tester);
    expect(inviati, ['voto']);
    expect(args.single, {'bersaglio': 'b'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi ha già votato aspetta gli altri', (tester) async {
    await _pump(
        tester,
        _ctx(_view(sub: 'voto', votato: 'nessuno', hannoVotato: const ['a', 'b'])));
    expect(find.textContaining('Hai votato: nessuno'), findsOneWidget);
    expect(find.text('Nessuno'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il conto alla rovescia pulsa sotto il minuto', (tester) async {
    await _pump(tester, _ctx(_view(timeLeft: 42)));
    expect(find.text('0:42'), findsOneWidget);
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a fine partita arriva il tripudio e il risultato',
      (tester) async {
    await _pump(
        tester,
        _ctx(_view(
          sub: 'over',
          over: true,
          result: {
            'vincitore': 'giocatori',
            'spia': 'b',
            'luogo': 'Museo',
            'motivo': 'I giocatori hanno scoperto la spia',
            'voti': {'a': 'b'},
          },
        )));
    expect(find.text('Avete scoperto la spia!'), findsOneWidget);
    expect(
        find.text('Il luogo era Museo · la spia era Bruno'), findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
