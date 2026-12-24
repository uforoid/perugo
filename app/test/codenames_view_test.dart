import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/codenames_view.dart';
import 'package:perudo_lan/games/game_ctx.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'codenames',
  title: 'Codenames',
  tagline: '',
  minPlayers: 4,
  maxPlayers: 8,
  accent: 0xFF1565C0,
  artAsset: 'assets/games/codenames.png',
  rules: '',
  create: _noGame,
);

const _seats = [
  {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 0},
  {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 0},
  {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': false, 'score': 0},
  {'id': 'd', 'name': 'Dario', 'connected': true, 'out': false, 'score': 0},
];

const _parole = [
  'casa', 'cane', 'luna', 'mare', 'sole',
  'gatto', 'tavolo', 'sedia', 'libro', 'penna',
  'fiore', 'fiume', 'monte', 'neve', 'vento',
  'cielo', 'terra', 'fuoco', 'acqua', 'pane',
  'vino', 'latte', 'mela', 'pera', 'limone',
];

List<String> _chiave() => [
      ...List.filled(9, 'blu'),
      ...List.filled(8, 'rosso'),
      ...List.filled(7, 'neutro'),
      'assassino',
    ];

List<Map<String, dynamic>> _griglia({int scoperte = 0, bool finita = false}) => [
      for (var i = 0; i < _parole.length; i++)
        {
          'parola': _parole[i],
          'scoperta': i < scoperte,
          if (i < scoperte || finita) 'colore': _chiave()[i],
        },
    ];

List<Map<String, dynamic>> _players() => [
      for (final s in _seats)
        {
          'id': s['id'],
          'name': s['name'],
          'connected': true,
          'out': false,
        }
    ];

Map<String, dynamic> _view({
  String sub = 'turno',
  bool over = false,
  String attiva = 'blu',
  Map<String, dynamic>? indizio,
  int tentativiRimasti = 0,
  int tentativiTotali = 0,
  int scoperte = 0,
  Map<String, dynamic>? result,
  Map<String, dynamic> me = const {
    'squadra': 'blu',
    'ruolo': 'capitano',
    'capitano': true,
    'chiave': <String>[],
  },
}) =>
    {
      'gameId': 'codenames',
      'phase': over ? 'over' : 'playing',
      'phaseName': over ? 'over' : sub,
      'you': 'a',
      'seats': _seats,
      'public': {
        'sub': over ? 'over' : sub,
        'squadraAttiva': attiva,
        'squadre': const {
          'blu': ['a', 'b'],
          'rosso': ['c', 'd'],
        },
        'capitani': const {'blu': 'a', 'rosso': 'c'},
        'indizio': indizio,
        'tentativiRimasti': tentativiRimasti,
        'tentativiTotali': tentativiTotali,
        'rimaste': const {'blu': 9, 'rosso': 8},
        'totali': const {'blu': 9, 'rosso': 8},
        'griglia': _griglia(scoperte: scoperte, finita: over),
        if (over) 'chiave': _chiave(),
        'players': _players(),
        'result': result,
      },
      'me': me,
    };

List<Map<String, dynamic>> _mosse = [];

GameCtx _ctx(Map<String, dynamic> view) => GameCtx(
      info: _info,
      myId: 'a',
      ownerId: null,
      view: view,
      onIntent: (name, [args]) =>
          _mosse.add({'nome': name, if (args != null) ...args}),
      onStart: () {},
      onRestart: () => _mosse.add({'nome': 'restart'}),
      isHostPhone: true,
    );

Future<void> _pump(WidgetTester tester, Map<String, dynamic> view) async {
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _mosse = [];
  await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: CodenamesView(c: _ctx(view)))));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('la griglia, le squadre e il campo indizio non sforano',
      (tester) async {
    await _pump(tester, _view());
    expect(tester.takeException(), isNull);
    expect(find.text('Squadra Blu'), findsOneWidget);
    expect(find.text('Squadra Rossa'), findsOneWidget);
    expect(find.text('9 / 9 parole'), findsOneWidget);
    expect(find.text('8 / 8 parole'), findsOneWidget);
    for (final p in _parole) {
      expect(find.text(p), findsOneWidget, reason: 'manca $p');
    }
    expect(find.text('Tocca a te: dai l\'indizio'), findsOneWidget);
    expect(find.text('Una sola parola…'), findsOneWidget);
  });

  testWidgets('il capitano manda parola e numero', (tester) async {
    await _pump(tester, _view());
    await tester.enterText(find.byType(TextField), 'animale');
    await tester.tap(find.text('3'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Dai l\'indizio'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_mosse, [
      {'nome': 'indizio', 'parola': 'animale', 'numero': 3}
    ]);
  });

  testWidgets('l\'agente tocca una parola coperta per indovinare',
      (tester) async {
    await _pump(
        tester,
        _view(
          sub: 'indovinare',
          indizio: const {'parola': 'animale', 'numero': 2},
          tentativiRimasti: 2,
          tentativiTotali: 3,
          me: const {
            'squadra': 'blu',
            'ruolo': 'agente',
            'capitano': false,
          },
        ));
    expect(find.text('Indizio: «animale» · 2'), findsOneWidget);
    expect(find.text('Tentativi rimasti'), findsOneWidget);
    expect(find.text('Tocca a te: indovina una parola'), findsOneWidget);
    expect(find.text('Basta, passiamo la mano'), findsOneWidget);
    await tester.tap(find.text('cane'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_mosse, [
      {'nome': 'scegli', 'indice': 1}
    ]);
    _mosse.clear();
    await tester.tap(find.text('Basta, passiamo la mano'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_mosse, [
      {'nome': 'ferma'}
    ]);
  });

  testWidgets('chi non è di turno aspetta e non ha comandi', (tester) async {
    await _pump(
        tester,
        _view(
          sub: 'turno',
          attiva: 'rosso',
          me: const {'squadra': 'blu', 'ruolo': 'agente', 'capitano': false},
        ));
    expect(find.text('Dai l\'indizio'), findsNothing);
    expect(find.text('Basta, passiamo la mano'), findsNothing);
    expect(find.textContaining('Aspetto l\'indizio di'), findsOneWidget);
  });

  testWidgets('a partita finita si vede il vincitore e la chiave tutta',
      (tester) async {
    await _pump(
        tester,
        _view(
          over: true,
          scoperte: 25,
          result: const {
            'vincitore': 'blu',
            'motivo': 'La squadra Blu ha trovato tutte le sue parole',
          },
        ));
    expect(tester.takeException(), isNull);
    expect(find.text('Vince la squadra Blu!'), findsOneWidget);
    expect(find.text('La squadra Blu ha trovato tutte le sue parole'),
        findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
    await tester.tap(find.text('Nuova partita'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_mosse, [
      {'nome': 'restart'}
    ]);
  });
}
