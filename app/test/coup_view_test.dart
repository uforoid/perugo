import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/coup_view.dart';
import 'package:perudo_lan/games/game_ctx.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'coup',
  title: 'Coup',
  tagline: '',
  minPlayers: 2,
  maxPlayers: 6,
  accent: 0xFF6A1B9A,
  artAsset: 'assets/games/coup.png',
  rules: '',
  create: _noGame,
);

const _seats = [
  {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 0},
  {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 0},
  {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': true, 'score': 0},
];

List<Map<String, dynamic>> _players() => [
      {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'coins': 2, 'cards': 2},
      {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'coins': 7, 'cards': 2},
      {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': true, 'coins': 0, 'cards': 0},
    ];

Map<String, dynamic> _view({
  String sub = 'turn',
  String? waiting = 'a',
  String? turn = 'a',
  bool over = false,
  List<String> scarti = const [],
  Map<String, dynamic>? azione,
  Map<String, dynamic>? blocco,
  String? perdi,
  List<Map<String, dynamic>>? pescate,
  String? result,
  int monete = 3,
}) =>
    {
      'gameId': 'coup',
      'phase': over ? 'over' : 'playing',
      'phaseName': over ? 'over' : sub,
      'you': 'a',
      'seats': _seats,
      'public': {
        'sub': sub,
        'turn': turn,
        'waiting': waiting,
        'perdi': perdi,
        'coda': const [],
        'mazzo': 9,
        'azione': azione,
        'blocco': blocco,
        'scarti': scarti,
        'players': _players(),
        'log': ['Comincia Anna.', 'Anna: Reddito.'],
        'result': result,
      },
      'me': {
        'carte': [
          {'id': 'c1', 'role': 'duca'},
          {'id': 'c2', 'role': 'contessa'},
        ],
        'monete': monete,
        if (pescate != null) 'pescate': pescate,
      },
    };

GameCtx _ctx(Map<String, dynamic> view,
        {void Function(String name, Map<String, dynamic>? args)? onIntent}) =>
    GameCtx(
      info: _info,
      myId: 'a',
      ownerId: null,
      view: view,
      onIntent: (name, [args]) => onIntent?.call(name, args),
      onStart: () {},
      onRestart: () {},
    );

Future<void> _pump(WidgetTester tester, GameCtx ctx) async {
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: CoupView(c: ctx))));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('mostra le carte, le monete e il tavolo senza overflow',
      (tester) async {
    await _pump(tester, _ctx(_view()));
    expect(find.text('Tocca a te: dichiara un\'azione'), findsOneWidget);
    expect(find.text('Duca'), findsWidgets);
    expect(find.text('Contessa'), findsWidgets);
    expect(find.text('Tassa: +3 monete. Blocca l\'Aiuto.'), findsOneWidget);
    expect(find.text('Le tue influenze'), findsOneWidget);
    expect(find.text('In gioco: 2'), findsOneWidget);
    expect(find.text('Mazzo: 9'), findsOneWidget);
    expect(find.text('Bruno'), findsWidgets);
    expect(find.text('Nessuna carta scoperta'), findsOneWidget);
    expect(find.text('Reddito'), findsOneWidget);
    expect(find.text('Colpo di Stato · 7 monete'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un\'azione con bersaglio chiede prima il bersaglio',
      (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(_view(), onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        }));
    await tester.tap(find.text('Assassinio · 3 monete'));
    await _settle(tester);
    expect(find.text('Assassinio — scegli il bersaglio'), findsOneWidget);
    await tester.tap(find.textContaining('Bruno · 7 monete'));
    await _settle(tester);
    expect(inviati, ['azione']);
    expect(args.single, {'tipo': 'assassinio', 'bersaglio': 'b'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('il reddito parte con un tocco solo', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(_view(), onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        }));
    await tester.tap(find.text('Reddito'));
    await _settle(tester);
    expect(inviati, ['azione']);
    expect(args.single, {'tipo': 'reddito'});
  });

  testWidgets('con 10 monete resta solo il Colpo di Stato', (tester) async {
    await _pump(tester, _ctx(_view(monete: 10)));
    expect(find.text('Hai 10 o più monete: devi fare un Colpo di Stato'),
        findsOneWidget);
    expect(find.text('Reddito'), findsNothing);
    expect(find.text('Colpo di Stato · 7 monete'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la finestra di sfida offre Sfido e Passo', (tester) async {
    final inviati = <String>[];
    await _pump(
        tester,
        _ctx(
          _view(
            sub: 'sfida',
            turn: 'b',
            azione: {
              'tipo': 'tassa',
              'attore': 'b',
              'bersaglio': null,
              'ruolo': 'duca',
            },
          ),
          onIntent: (n, a) => inviati.add(n),
        ));
    expect(find.text('Sfidi Bruno o passi?'), findsOneWidget);
    expect(find.text('Bruno: Tassa'), findsOneWidget);
    expect(find.text('Tocca un ruolo'), findsNothing);
    await tester.tap(find.text('Sfido!'));
    await _settle(tester);
    expect(inviati, ['sfida']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la finestra di blocco propone i ruoli giusti', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(
            sub: 'blocco',
            turn: 'b',
            azione: {
              'tipo': 'ruba',
              'attore': 'b',
              'bersaglio': 'a',
              'ruolo': 'capitano',
            },
          ),
          onIntent: (n, a) {
            inviati.add(n);
            args.add(a);
          },
        ));
    expect(find.text('Blocco con Capitano'), findsOneWidget);
    expect(find.text('Blocco con Ambasciatore'), findsOneWidget);
    expect(find.text('Blocco con Duca'), findsNothing);
    await tester.tap(find.text('Blocco con Ambasciatore'));
    await _settle(tester);
    expect(inviati, ['blocca']);
    expect(args.single, {'ruolo': 'ambasciatore'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('il blocco si può sfidare', (tester) async {
    final inviati = <String>[];
    await _pump(
        tester,
        _ctx(
          _view(
            sub: 'sfidaBlocco',
            turn: 'b',
            azione: {
              'tipo': 'assassinio',
              'attore': 'b',
              'bersaglio': 'a',
              'ruolo': 'killer',
            },
            blocco: {'chi': 'b', 'ruolo': 'contessa'},
          ),
          onIntent: (n, a) => inviati.add(n),
        ));
    expect(find.text('Sfidi il blocco di Bruno?'), findsOneWidget);
    expect(find.text('Bruno blocca con Contessa'), findsWidgets);
    await tester.tap(find.text('Sfido il blocco!'));
    await _settle(tester);
    expect(inviati, ['sfida']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('perdere un\'influenza rende le carte toccabili', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(sub: 'perdi', waiting: 'a', perdi: 'a'),
          onIntent: (n, a) {
            inviati.add(n);
            args.add(a);
          },
        ),
        );
    expect(find.text('Perdi un\'influenza: tocca la carta da scoprire'),
        findsOneWidget);
    await tester.tap(find.text('Duca'));
    await _settle(tester);
    expect(inviati, ['perdi']);
    expect(args.single, {'carta': 'c1'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('lo scambio fa scegliere le carte da tenere', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(
            sub: 'scambio',
            waiting: 'a',
            azione: {
              'tipo': 'scambio',
              'attore': 'a',
              'bersaglio': null,
              'ruolo': 'ambasciatore',
            },
            pescate: [
              {'id': 'p1', 'role': 'killer'},
              {'id': 'p2', 'role': 'capitano'},
            ],
          ),
          onIntent: (n, a) {
            inviati.add(n);
            args.add(a);
          },
        ));
    expect(find.text('Carte pescate: tienine 2 su 4'), findsOneWidget);
    expect(find.text('Killer'), findsWidgets);
    // si tengono le due carte di partenza e si conferma
    await tester.tap(find.text('Conferma lo scambio'));
    await _settle(tester);
    expect(inviati, ['tieni']);
    expect(args.single, {
      'carte': ['c1', 'c2'],
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('le carte scoperte finiscono nel mazzetto', (tester) async {
    await _pump(tester, _ctx(_view(scarti: ['killer', 'duca', 'contessa'])));
    expect(find.text('Carte scoperte (3)'), findsOneWidget);
    expect(find.text('Killer'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('non è il mio turno: nessun pulsante', (tester) async {
    await _pump(tester, _ctx(_view(waiting: 'b', turn: 'b')));
    expect(find.text('Tocca a Bruno'), findsOneWidget);
    expect(find.text('Aspetto gli altri giocatori…'), findsOneWidget);
    expect(find.text('Reddito'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a fine partita arriva il tripudio e si ricomincia',
      (tester) async {
    final inviati = <String>[];
    await _pump(
        tester,
        _ctx(
          _view(sub: 'over', over: true, waiting: null, turn: null, result: 'a'),
          onIntent: (n, a) => inviati.add(n),
        ));
    expect(find.text('Hai vinto!'), findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
