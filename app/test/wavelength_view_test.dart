import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/game_ctx.dart';
import 'package:perudo_lan/games/wavelength_view.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'wavelength',
  title: 'Wavelength',
  tagline: '',
  minPlayers: 3,
  maxPlayers: 8,
  accent: 0xFF7B1FA2,
  artAsset: 'assets/games/wavelength.png',
  rules: '',
  create: _noGame,
);

const _seats = [
  {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 0},
  {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 0},
  {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': false, 'score': 0},
];

Map<String, dynamic> _view({
  String sub = 'indizio',
  bool over = false,
  String indovino = 'a',
  String? indizio,
  bool svelato = false,
  int? bersaglio,
  int? media,
  Map<String, dynamic>? lastResult,
  Map<String, dynamic>? result,
  int punteggio = 0,
  Map<String, int> stime = const {},
  int? miaStima,
  bool psychicMe = true,
}) =>
    {
      'gameId': 'wavelength',
      'phase': over ? 'over' : 'playing',
      'phaseName': over ? 'over' : sub,
      'you': 'a',
      'seats': _seats,
      'public': {
        'round': 1,
        'maxRounds': 8,
        'punteggio': punteggio,
        'obiettivo': 20,
        'indovino': indovino,
        'carta': {'sinistra': 'Caldo', 'destra': 'Freddo'},
        'indizio': indizio,
        'stime': stime,
        'stimeAttese': 2,
        'stimeRicevute': stime.length,
        if (svelato) 'media': media,
        if (svelato) 'bersaglio': bersaglio,
        'lastResult': lastResult,
        'result': result,
        'players': [
          for (final s in _seats)
            {
              'id': s['id'],
              'name': s['name'],
              'connected': true,
              'out': false,
              'score': punteggio,
              'indovino': s['id'] == indovino,
              'stimato': stime.containsKey(s['id']),
            }
        ],
      },
      'me': {
        if (psychicMe && !svelato) 'bersaglio': bersaglio ?? 40,
        'sonoIndovino': psychicMe,
        'miaStima': miaStima,
        'possoIndiziare': sub == 'indizio' && psychicMe && !over,
        'possoStimare': sub == 'stima' && !psychicMe && miaStima == null,
        'maxClueLength': 60,
      },
    };

GameCtx _ctx(
  Map<String, dynamic> view, {
  void Function(String name, Map<String, dynamic>? args)? onIntent,
  String myId = 'a',
}) =>
    GameCtx(
      info: _info,
      myId: myId,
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
  await tester
      .pumpWidget(MaterialApp(home: Scaffold(body: WavelengthView(c: ctx))));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('l\'indovino vede il campo per l\'indizio e il bersaglio',
      (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(sub: 'indizio', bersaglio: 40),
        onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        },
      ),
    );
    expect(find.text('Tocca a te: dai l\'indizio'), findsOneWidget);
    expect(find.text('Caldo'), findsWidgets);
    expect(find.text('Freddo'), findsWidgets);
    expect(find.text('Round 1/8'), findsOneWidget);
    expect(find.text('Punti 0/20'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'una zuppa bollente');
    await _settle(tester);
    await tester.tap(find.text('Manda l\'indizio'));
    await _settle(tester);
    expect(inviati, ['indizio']);
    expect(args.single, {'testo': 'una zuppa bollente'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('senza indizio il pulsante è spento', (tester) async {
    await _pump(tester, _ctx(_view(sub: 'indizio')));
    final button = tester.widget<InkWell>(find.ancestor(
        of: find.text('Manda l\'indizio'), matching: find.byType(InkWell)));
    expect(button.onTap, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi non è l\'indovino aspetta l\'indizio', (tester) async {
    await _pump(
      tester,
      _ctx(
        _view(sub: 'indizio', indovino: 'b', psychicMe: false),
        myId: 'a',
      ),
    );
    expect(find.text('Bruno sta pensando all\'indizio…'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la stima si conferma con lo slider', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'stima',
          indovino: 'b',
          psychicMe: false,
          indizio: 'una zuppa bollente',
          stime: const {},
        ),
        onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        },
      ),
    );
    expect(find.text('Tocca a te: stima la posizione'), findsOneWidget);
    expect(find.text('una zuppa bollente'), findsOneWidget);
    expect(find.text('Conferma stima (50)'), findsOneWidget);
    await tester.tap(find.text('Conferma stima (50)'));
    await _settle(tester);
    expect(inviati, ['stima']);
    expect(args.single, {'valore': 50});
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi ha già stimato aspetta gli altri', (tester) async {
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'stima',
          indovino: 'b',
          psychicMe: false,
          indizio: 'una zuppa bollente',
          miaStima: 40,
          stime: const {'a': 40},
        ),
      ),
    );
    expect(find.text('Hai stimato 40: aspettiamo gli altri…'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il risultato mostra distanza, punti e il pulsante del round',
      (tester) async {
    final inviati = <String>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'risultato',
          svelato: true,
          indovino: 'b',
          psychicMe: false,
          indizio: 'una zuppa bollente',
          bersaglio: 45,
          media: 40,
          punteggio: 4,
          stime: const {'a': 40, 'b': 30, 'c': 50},
          lastResult: const {
            'round': 1,
            'media': 40,
            'bersaglio': 45,
            'distanza': 5,
            'punti': 4,
          },
        ),
        onIntent: (n, a) => inviati.add(n),
      ),
    );
    expect(find.text('Distanza 5 → +4 punti'), findsOneWidget);
    expect(find.text('Lancetta 40 · Bersaglio 45'), findsWidgets);
    expect(find.text('Prossimo round'), findsOneWidget);
    await tester.tap(find.text('Prossimo round'));
    await _settle(tester);
    expect(inviati, ['prossimo']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a fine partita arriva il tripudio e il risultato',
      (tester) async {
    await _pump(
      tester,
      _ctx(_view(
        sub: 'over',
        over: true,
        svelato: true,
        bersaglio: 45,
        media: 45,
        punteggio: 20,
        result: const {
          'punteggio': 20,
          'obiettivo': 20,
          'vittoria': true,
          'round': 5,
        },
      )),
    );
    expect(find.text('Vittoria! 20/20 punti'), findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('una sconfitta di misura non festeggia', (tester) async {
    await _pump(
      tester,
      _ctx(_view(
        sub: 'over',
        over: true,
        svelato: true,
        bersaglio: 45,
        media: 45,
        punteggio: 17,
        result: const {
          'punteggio': 17,
          'obiettivo': 20,
          'vittoria': false,
          'round': 8,
        },
      )),
    );
    expect(find.text('Round finiti: 17/20'), findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
