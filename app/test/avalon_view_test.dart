import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/avalon_view.dart';
import 'package:perudo_lan/games/game_ctx.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'avalon',
  title: 'The Resistance: Avalon',
  tagline: '',
  minPlayers: 5,
  maxPlayers: 10,
  accent: 0xFF2E7D32,
  artAsset: 'assets/games/avalon.png',
  rules: '',
  create: _noGame,
);

const _seats = [
  {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 0},
  {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 0},
  {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': false, 'score': 0},
  {'id': 'd', 'name': 'Dario', 'connected': true, 'out': false, 'score': 0},
  {'id': 'e', 'name': 'Elena', 'connected': true, 'out': false, 'score': 0},
  {'id': 'f', 'name': 'Fabio', 'connected': true, 'out': false, 'score': 0},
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
  String sub = 'proposta',
  bool over = false,
  String? capo = 'a',
  int missione = 1,
  int rifiuti = 1,
  List<String>? squadra,
  Map<String, dynamic> voti = const {},
  List<Map<String, dynamic>>? risultati,
  Map<String, dynamic>? result,
  Map<String, dynamic> me = const {
    'ruolo': 'merlino',
    'nome': 'Merlino',
    'vedi': ['b', 'd'],
  },
}) =>
    {
      'gameId': 'avalon',
      'phase': over ? 'over' : 'playing',
      'phaseName': over ? 'over' : sub,
      'you': 'a',
      'seats': _seats,
      'public': {
        'sub': over ? 'over' : sub,
        'missione': missione,
        'missioniTotali': 5,
        'missioniPerVincere': 3,
        'rifiutiPerPerdere': 5,
        'taglie': const [2, 3, 4, 3, 4],
        'dimensione': 2,
        'capo': capo,
        'rifiuti': rifiuti,
        'squadra': squadra,
        'voti': voti,
        'risultati': risultati ?? const [],
        'bersaglio': null,
        'players': _players(),
        'log': const ['Anna propone: Anna, Bruno.'],
        'result': result,
      },
      'me': me,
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
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: AvalonView(c: ctx))));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('la scheda ruolo, le missioni e il tavolo non sforano',
      (tester) async {
    await _pump(tester, _ctx(_view()));
    expect(find.text('Merlino · Buono'), findsOneWidget);
    expect(find.text('Vedi chi sono i Malvagi, ma non Mordred.'), findsOneWidget);
    expect(find.text('Vedi come Malvagi: Bruno, Dario'), findsOneWidget);
    expect(find.text('Missione 1 di 5'), findsOneWidget);
    expect(find.text('Si vince a 3'), findsOneWidget);
    expect(find.text('Rifiuti 1/5'), findsOneWidget);
    expect(find.text('Ruolo: Merlino'), findsOneWidget);
    expect(find.text('M1'), findsOneWidget);
    expect(find.text('M5'), findsOneWidget);
    expect(find.text('Il tavolo'), findsOneWidget);
    expect(find.text('Bruno'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il capo sceglie due giocatori e propone la squadra',
      (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(_view(), onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        }));
    expect(find.text('Scegli 2 giocatori per la missione 1'), findsOneWidget);
    expect(find.text('Selezionati 0/2'), findsOneWidget);
    // Il pulsante è spento finché la squadra non è completa.
    await tester.tap(find.text('Proponi la squadra'));
    await _settle(tester);
    expect(inviati, isEmpty);
    await tester.tap(find.text('Anna (tu)').first);
    await _settle(tester);
    await tester.tap(find.text('Bruno').last);
    await _settle(tester);
    expect(find.text('Squadra pronta: Anna, Bruno'), findsOneWidget);
    await tester.tap(find.text('Proponi la squadra'));
    await _settle(tester);
    expect(inviati, ['proposta']);
    expect((args.single!['squadra'] as List).toSet(), {'a', 'b'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('il voto manda sì e no', (tester) async {
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(sub: 'voto', squadra: const ['a', 'b']),
          onIntent: (n, a) => args.add(a),
        ));
    expect(find.text('Tocca a te: approvi la squadra?'), findsOneWidget);
    expect(find.text('Voti pubblici: 0/6'), findsOneWidget);
    await tester.tap(find.text('No'));
    await _settle(tester);
    expect(args.single, {'si': false});
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi ha già votato aspetta gli altri', (tester) async {
    await _pump(
        tester,
        _ctx(_view(
          sub: 'voto',
          squadra: const ['a', 'b'],
          voti: const {'a': true, 'b': false},
        )));
    expect(find.text('Aspetto gli altri voti…'), findsWidgets);
    expect(find.text('No'), findsNothing);
    expect(find.text('Voti pubblici: 2/6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in missione un malvagio può far fallire, un buono no',
      (tester) async {
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(
            sub: 'missione',
            squadra: const ['a', 'b'],
            me: const {
              'ruolo': 'morgana',
              'nome': 'Morgana',
              'complici': ['b'],
            },
          ),
          onIntent: (n, a) => args.add(a),
        ));
    expect(find.text('Sei in missione: riuscita o fallita?'), findsOneWidget);
    expect(find.text('Falla fallire'), findsOneWidget);
    await tester.tap(find.text('Falla fallire'));
    await _settle(tester);
    expect(args.single, {'fallisci': true});
    expect(find.text('Scelta inviata: aspetto gli altri…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un buono in missione ha un solo pulsante', (tester) async {
    await _pump(
        tester,
        _ctx(_view(sub: 'missione', squadra: const ['a', 'b'])));
    expect(find.text('Missione riuscita'), findsOneWidget);
    expect(find.text('Falla fallire'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi non è in missione aspetta', (tester) async {
    await _pump(
        tester,
        _ctx(_view(sub: 'missione', squadra: const ['b', 'c'])));
    expect(find.text('La squadra sta scegliendo…'), findsOneWidget);
    expect(find.text('Missione riuscita'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('l\'Assassino sceglie il bersaglio', (tester) async {
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(
          _view(
            sub: 'assassino',
            me: const {
              'ruolo': 'assassino',
              'nome': 'Assassino',
              'complici': ['b'],
            },
          ),
          onIntent: (n, a) => args.add(a),
        ));
    expect(find.text('Tocca a te: chi è Merlino?'), findsOneWidget);
    expect(find.text('Selezionati 0/1'), findsOneWidget);
    await tester.tap(find.text('Ciro').last);
    await _settle(tester);
    expect(find.text('Squadra pronta: Ciro'), findsOneWidget);
    await tester.tap(find.text('Colpisci'));
    await _settle(tester);
    expect(args.single, {'bersaglio': 'c'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('la fine mostra i vincitori e tutti i ruoli', (tester) async {
    var riavviata = false;
    await _pump(
        tester,
        _ctx(
          _view(
            over: true,
            capo: null,
            risultati: const [
              {'missione': 1, 'esito': 'riuscita', 'squadra': ['a', 'b']},
              {'missione': 2, 'esito': 'riuscita', 'squadra': ['a', 'b']},
              {'missione': 3, 'esito': 'riuscita', 'squadra': ['a', 'b']},
            ],
            result: const {
              'vincitore': 'malvagi',
              'motivo': 'L\'Assassino ha trovato Merlino',
              'ruoli': [
                {'seat': 'a', 'nome': 'Anna', 'ruolo': 'merlino'},
                {'seat': 'b', 'nome': 'Bruno', 'ruolo': 'assassino'},
                {'seat': 'c', 'nome': 'Ciro', 'ruolo': 'fedele'},
                {'seat': 'd', 'nome': 'Dario', 'ruolo': 'morgana'},
                {'seat': 'e', 'nome': 'Elena', 'ruolo': 'percival'},
                {'seat': 'f', 'nome': 'Fabio', 'ruolo': 'fedele'},
              ],
            },
            missione: 4,
          ),
          onRestart: () => riavviata = true,
        ));
    expect(find.text('Partita finita'), findsOneWidget);
    expect(find.text('Vincono i Malvagi!'), findsOneWidget);
    expect(find.text('L\'Assassino ha trovato Merlino'), findsOneWidget);
    expect(find.text('Tutti i ruoli'), findsOneWidget);
    expect(find.text('Mordred'), findsNothing);
    expect(find.text('Percival'), findsOneWidget);
    await tester.tap(find.text('Nuova partita'));
    await _settle(tester);
    expect(riavviata, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('una proposta respinta resta leggibile sul tavolo',
      (tester) async {
    await _pump(
        tester,
        _ctx(_view(
          capo: 'b',
          rifiuti: 3,
          squadra: null,
          voti: const {'a': false, 'b': false, 'c': true},
        )));
    expect(find.text('Sceglie la squadra (2)'), findsNothing);
    expect(find.text('Bruno sceglie la squadra (2)'), findsOneWidget);
    expect(find.text('Aspetto la squadra di Bruno…'), findsOneWidget);
    expect(find.text('Rifiuti 3/5'), findsOneWidget);
    expect(find.text('Proponi la squadra'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
