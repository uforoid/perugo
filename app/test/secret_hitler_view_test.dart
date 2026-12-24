import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/game_ctx.dart';
import 'package:perudo_lan/games/secret_hitler_view.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'secret_hitler',
  title: 'Secret Hitler',
  tagline: '',
  minPlayers: 5,
  maxPlayers: 10,
  accent: 0xFF37474F,
  artAsset: 'assets/games/secret_hitler.png',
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
  String sub = 'elezione',
  bool over = false,
  List<String> sbirciate = const [],
  String? presidente = 'a',
  String? cancelliere,
  int liberali = 2,
  int fascisti = 3,
  int elezioniFallite = 1,
  List<String> candidati = const ['b', 'c', 'd'],
  Map<String, dynamic> voti = const {},
  List<String> mano = const [],
  String? potere,
  String? indagato,
  Map<String, dynamic>? result,
  Map<String, dynamic>? me,
}) {
  final meBase = me ??
      const {
        'ruolo': 'fascista',
        'nomeRuolo': 'Fascista',
        'descrizione': 'Vedi gli altri Fascisti e sai chi è Hitler.',
        'conosci': ['c'],
        'indagini': {'d': 'liberale'},
      };
  return {
    'gameId': 'secret_hitler',
    'phase': over ? 'over' : 'playing',
    'phaseName': over ? 'over' : sub,
    'you': 'a',
    'seats': _seats,
    'public': {
      'sub': over ? 'over' : sub,
      'presidente': presidente,
      'presidentePrecedente': null,
      'cancelliere': cancelliere,
      'cancellierePrecedente': null,
      'elezioniFallite': elezioniFallite,
      'elezioniPerCaos': 3,
      'liberali': liberali,
      'fascisti': fascisti,
      'liberaliPerVincere': 5,
      'fascistiPerVincere': 6,
      'politiche': const ['liberale', 'fascista'],
      'mazzo': 11,
      'scarti': 2,
      'voti': voti,
      'candidati': candidati,
      'attesa': presidente,
      'potere': potere,
      'indagato': indagato,
      'players': _players(),
      'log': const ['Anna candida Bruno a Cancelliere.'],
      'result': result,
    },
    'me': <String, dynamic>{
      ...meBase,
      if (mano.isNotEmpty) 'mano': mano,
      if (sbirciate.isNotEmpty) 'sbirciate': sbirciate,
    },
  };
}

GameCtx _ctx(
  Map<String, dynamic> view, {
  void Function(String name, Map<String, dynamic>? args)? onIntent,
  VoidCallback? onRestart,
}) =>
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
  await tester
      .pumpWidget(MaterialApp(home: Scaffold(body: SecretHitlerView(c: ctx))));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('plancia, scheda ruolo e contatori non sforano', (tester) async {
    await _pump(tester, _ctx(_view()));
    expect(find.text('Liberali 2/5'), findsOneWidget);
    expect(find.text('Fascisti 3/6'), findsOneWidget);
    expect(find.text('Mazzo 11'), findsOneWidget);
    expect(find.text('Scarti 2'), findsOneWidget);
    expect(find.text('Ruolo: Fascista'), findsOneWidget);
    expect(find.text('Fascista · Fascista'), findsOneWidget);
    expect(find.text('Fascisti con te: Ciro'), findsOneWidget);
    expect(find.text('Le tue indagini'), findsOneWidget);
    expect(find.text('Dario'), findsWidgets);
    expect(find.text('Politiche liberali 2/5'), findsOneWidget);
    expect(find.text('Politiche fasciste 3/6'), findsOneWidget);
    expect(find.text('Il tavolo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il Presidente sceglie il Cancelliere fra i candidati',
      (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
        tester,
        _ctx(_view(), onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        }));
    expect(find.text('Tocca a te: scegli il Cancelliere'), findsOneWidget);
    expect(find.text('Candidati possibili: 3 · elezioni fallite 1/3'),
        findsOneWidget);
    expect(find.text('Scegli chi affiancarti come Cancelliere'), findsOneWidget);
    await tester.tap(find.text('Ciro').last);
    await _settle(tester);
    expect(inviati, ['candidato']);
    expect(args.single, {'bersaglio': 'c'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi non è Presidente aspetta', (tester) async {
    await _pump(tester, _ctx(_view(presidente: 'b')));
    expect(find.text('Bruno sceglie il Cancelliere'), findsOneWidget);
    expect(find.text('Scegli chi affiancarti come Cancelliere'), findsNothing);
    expect(find.text('Aspetto la scelta di Bruno…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il voto manda sì e no', (tester) async {
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(sub: 'voto', cancelliere: 'b'),
        onIntent: (n, a) => args.add(a),
      ),
    );
    expect(find.text('Tocca a te: approvi Bruno?'), findsOneWidget);
    expect(find.text('Voti pubblici: 0/6 · elezioni fallite 1/3'),
        findsOneWidget);
    await tester.tap(find.text('Sì'));
    await _settle(tester);
    expect(args.single, {'si': true});
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi ha già votato aspetta gli altri', (tester) async {
    await _pump(
      tester,
      _ctx(_view(
        sub: 'voto',
        cancelliere: 'b',
        voti: const {'a': true, 'b': false},
      )),
    );
    expect(find.text('Aspetto gli altri voti…'), findsWidgets);
    expect(find.text('No'), findsNothing);
    expect(find.text('Voti pubblici: 2/6 · elezioni fallite 1/3'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il Presidente scarta una delle tre politiche', (tester) async {
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'legislativa',
          mano: const ['fascista', 'fascista', 'liberale'],
        ),
        onIntent: (n, a) => args.add(a),
      ),
    );
    expect(find.text('Tocca a te: scarta una politica'), findsOneWidget);
    expect(find.text('Le tue tre politiche: scartane una coperta'),
        findsOneWidget);
    expect(find.text('Fascista'), findsNWidgets(2));
    // Una carta liberale, più l'esito dell'indagine su Dario.
    expect(find.text('Liberale'), findsNWidgets(2));
    await tester.tap(find.text('Scarta').first);
    await _settle(tester);
    expect(args.single, {'politica': 'fascista'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('il Cancelliere promulga una delle due politiche', (tester) async {
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'legislativa2',
          cancelliere: 'a',
          mano: const ['fascista', 'liberale'],
        ),
        onIntent: (n, a) => args.add(a),
      ),
    );
    expect(find.text('Tocca a te: promulga una politica'), findsOneWidget);
    expect(find.text('Le due politiche ricevute: promulgane una'),
        findsOneWidget);
    await tester.tap(find.text('Promulga').last);
    await _settle(tester);
    expect(args.single, {'politica': 'liberale'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('il potere di Indagine sceglie un bersaglio', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(sub: 'potere', potere: 'indaga', indagato: 'd'),
        onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        },
      ),
    );
    expect(find.text('Tocca a te: Indagine'), findsOneWidget);
    expect(
        find.text('Indaga un giocatore: saprai se è Fascista o Liberale'),
        findsOneWidget);
    // Il Presidente non può scegliere se stesso.
    expect(find.text('Anna (tu)'), findsNothing);
    await tester.tap(find.text('Elena').last);
    await _settle(tester);
    expect(inviati, ['indaga']);
    expect(args.single, {'bersaglio': 'e'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('il potere di Esecuzione sceglie un bersaglio', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(sub: 'potere', potere: 'esecuzione'),
        onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        },
      ),
    );
    expect(find.text('Tocca a te: Esecuzione'), findsOneWidget);
    await tester.tap(find.text('Fabio').last);
    await _settle(tester);
    expect(inviati, ['esecuzione']);
    expect(args.single, {'bersaglio': 'f'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('la rivelazione finale mostra i ruoli e riparte', (tester) async {
    var ripartita = false;
    await _pump(
      tester,
      _ctx(
        _view(
          over: true,
          sub: 'over',
          result: const {
            'vincitore': 'liberali',
            'motivo': 'Hitler è stato giustiziato',
            'ruoli': [
              {'seat': 'a', 'nome': 'Anna', 'ruolo': 'fascista'},
              {'seat': 'b', 'nome': 'Bruno', 'ruolo': 'liberale'},
              {'seat': 'c', 'nome': 'Ciro', 'ruolo': 'hitler'},
              {'seat': 'd', 'nome': 'Dario', 'ruolo': 'liberale'},
              {'seat': 'e', 'nome': 'Elena', 'ruolo': 'liberale'},
              {'seat': 'f', 'nome': 'Fabio', 'ruolo': 'liberale'},
            ],
          },
        ),
        onRestart: () => ripartita = true,
      ),
    );
    expect(find.text('Vincono i Liberali!'), findsOneWidget);
    expect(find.text('Hitler è stato giustiziato'), findsOneWidget);
    expect(find.text('Tutti i ruoli'), findsOneWidget);
    expect(find.text('Hitler'), findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
    await tester.tap(find.text('Nuova partita'));
    await _settle(tester);
    expect(ripartita, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un Liberale non vede compagni né indagini', (tester) async {
    await _pump(
      tester,
      _ctx(_view(
        me: const {
          'ruolo': 'liberale',
          'nomeRuolo': 'Liberale',
          'descrizione': 'Non sai nulla di nessuno: la tua arma è il ragionamento.',
          'conosci': <String>[],
          'indagini': <String, String>{},
        },
      )),
    );
    expect(find.text('Ruolo: Liberale'), findsOneWidget);
    expect(find.text('Liberale · Liberale'), findsOneWidget);
    expect(find.text('Non conosci nessuno: ascolta, conta le politiche, vota.'),
        findsOneWidget);
    expect(find.text('Le tue indagini'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il potere di Sbirciata mostra le tre leggi e si chiude',
      (tester) async {
    final inviati = <String>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'potere',
          potere: 'sbircia',
          sbirciate: const ['fascista', 'liberale', 'fascista'],
        ),
        onIntent: (n, a) => inviati.add(n),
      ),
    );
    expect(find.text('Tocca a te: Sbirciata'), findsOneWidget);
    expect(
        find.text('Sbirci le prossime tre leggi: 2 fasciste, 1 liberali'),
        findsOneWidget);
    // Nessun bersaglio da scegliere: solo il pulsante di conferma.
    expect(find.text('Anna (tu)'), findsNothing);
    await tester.tap(find.text('Ho visto, copri la pila'));
    await _settle(tester);
    expect(inviati, ['sbircia']);
    expect(tester.takeException(), isNull);
  });
}
