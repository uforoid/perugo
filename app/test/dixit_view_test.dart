import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_engine/party_engine.dart';
import 'package:perudo_lan/games/dixit_view.dart';
import 'package:perudo_lan/games/game_ctx.dart';

PartyGame _noGame(Random rng) => throw UnimplementedError();

const _info = GameInfo(
  id: 'dixit',
  title: 'Dixit',
  tagline: '',
  minPlayers: 3,
  maxPlayers: 6,
  accent: 0xFF3F51B5,
  artAsset: 'assets/games/dixit.png',
  rules: '',
  create: _noGame,
);

const _seats = [
  {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 3},
  {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 5},
  {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': false, 'score': 0},
];

List<Map<String, dynamic>> _players({String? narratore = 'a'}) => [
      for (final s in _seats)
        {
          'id': s['id'],
          'name': s['name'],
          'connected': true,
          'out': false,
          'score': s['score'],
          'narratore': s['id'] == narratore,
          'handCount': 6,
          'haScelto': false,
          'haVotato': false,
        },
    ];

Map<String, dynamic> _rivelazione() => {
      'round': 1,
      'tipo': 'misto',
      'punti': {'a': 3, 'b': 5, 'c': 0},
      'carte': [
        {
          'carta': 3,
          'owner': 'a',
          'nome': 'Anna',
          'narratore': true,
          'voti': ['b'],
        },
        {
          'carta': 9,
          'owner': 'b',
          'nome': 'Bruno',
          'narratore': false,
          'voti': ['c'],
        },
        {
          'carta': 14,
          'owner': 'c',
          'nome': 'Ciro',
          'narratore': false,
          'voti': <String>[],
        },
      ],
      'voti': [
        {'chi': 'b', 'nome': 'Bruno', 'carta': 3, 'giusto': true},
        {'chi': 'c', 'nome': 'Ciro', 'carta': 9, 'giusto': false},
      ],
    };

Map<String, dynamic> _view({
  String sub = 'racconto',
  bool over = false,
  int round = 1,
  String? narratore = 'a',
  String testo = '',
  List<int> tavolo = const [],
  List<int> mano = const [7, 11, 22],
  int? cartaRacconto,
  int? scelta,
  int? voto,
  bool puoiRaccontare = false,
  bool puoiScegliere = false,
  bool puoiVotare = false,
  List<int> carteVotabili = const [],
  Map<String, dynamic>? rivelazione,
  Map<String, dynamic>? result,
}) =>
    {
      'gameId': 'dixit',
      'phase': over ? 'over' : 'playing',
      'phaseName': over ? 'over' : sub,
      'you': 'a',
      'seats': _seats,
      'minPlayers': 3,
      'maxPlayers': 6,
      'canStart': false,
      'canJoin': false,
      'public': {
        'round': round,
        'sub': over ? 'over' : sub,
        'narratore': narratore,
        'testo': testo,
        'manoSize': 6,
        'puntiPerVincere': 20,
        'deckCount': 12,
        'scartiCount': 0,
        'tavolo': tavolo,
        'scelti': const <String>[],
        'votato': const <String>[],
        'attesaScelte': 2,
        'attesaVoti': 2,
        'players': _players(narratore: narratore),
        'rivelazione': rivelazione,
        'result': result,
      },
      'me': {
        'mano': mano,
        'sonoNarratore': narratore == 'a',
        if (narratore == 'a') 'cartaRacconto': cartaRacconto,
        'scelta': scelta,
        'voto': voto,
        'puoiRaccontare': puoiRaccontare,
        'puoiScegliere': puoiScegliere,
        'puoiVotare': puoiVotare,
        'carteVotabili': carteVotabili,
      },
    };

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
      isHostPhone: true,
    );

Future<void> _pump(WidgetTester tester, GameCtx ctx) async {
  tester.view.physicalSize = const Size(720, 1280);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: DixitView(c: ctx))));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('racconto: il narratore sceglie la carta, scrive e conferma',
      (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'racconto',
          mano: const [7, 11, 22],
          puoiRaccontare: true,
        ),
        onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        },
      ),
    );
    expect(find.text('Tocca a te: racconta una carta'), findsOneWidget);
    expect(find.text('Le tue carte: toccane una da raccontare'), findsOneWidget);
    expect(find.text('Scegli prima una carta'), findsOneWidget);
    expect(find.byKey(const Key('dixit-testo')), findsOneWidget);

    // prima la carta, poi l'indizio
    await tester.tap(find.byKey(const ValueKey('dixit-mano-11')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('dixit-testo')), 'Una notte');
    await _settle(tester);
    expect(find.text('Racconta la carta'), findsOneWidget);
    await tester.tap(find.text('Racconta la carta'));
    await _settle(tester);
    expect(inviati, ['racconto']);
    expect(args.single, {'carta': 11, 'testo': 'Una notte'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('senza carta o senza indizio non si invia nulla', (tester) async {
    final inviati = <String>[];
    await _pump(
      tester,
      _ctx(
        _view(puoiRaccontare: true),
        onIntent: (n, a) => inviati.add(n),
      ),
    );
    await tester.enterText(find.byKey(const Key('dixit-testo')), 'Rosso');
    await _settle(tester);
    await tester.tap(find.text('Scegli prima una carta'));
    await _settle(tester);
    expect(inviati, isEmpty);
    // carta scelta ma indizio vuoto: niente da mandare
    await tester.tap(find.byKey(const ValueKey('dixit-mano-7')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('dixit-testo')), '   ');
    await _settle(tester);
    await tester.tap(find.text('Racconta la carta'));
    await _settle(tester);
    expect(inviati, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi non è narratore aspetta l\'indizio', (tester) async {
    await _pump(tester, _ctx(_view(sub: 'racconto', narratore: 'b')));
    expect(find.text('Tocca a te: racconta una carta'), findsNothing);
    expect(find.textContaining('sta scrivendo l\'indizio'), findsOneWidget);
    expect(find.textContaining('sta scegliendo la carta'), findsOneWidget);
    expect(find.byKey(const Key('dixit-testo')), findsNothing);
    expect(find.byKey(const Key('dixit-racconta')), findsNothing);
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('l\'indizio scritto diventa un pannello leggibile',
      (tester) async {
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'scelta',
          testo: 'Il primo giorno di scuola',
          puoiScegliere: true,
        ),
      ),
    );
    expect(find.byKey(const Key('dixit-indizio')), findsOneWidget);
    expect(find.text('Il primo giorno di scuola'), findsOneWidget);
    expect(find.text('L\'indizio di Anna'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scelta: si tocca una carta e si conferma', (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'scelta',
          testo: 'Rosso',
          mano: const [7, 11, 22],
          puoiScegliere: true,
        ),
        onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        },
      ),
    );
    expect(find.text('Scegli una tua carta che sta bene con l\'indizio'),
        findsOneWidget);
    expect(find.text('Tocca una carta per nasconderla'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dixit-mano-22')));
    await _settle(tester);
    expect(find.text('Nascondi questa carta tra le altre'), findsOneWidget);
    await tester.tap(find.text('Nascondi questa carta tra le altre'));
    await _settle(tester);
    expect(inviati, ['scegli']);
    expect(args.single, {'carta': 22});
    expect(tester.takeException(), isNull);
  });

  testWidgets('voto: i pulsanti stanno sulle carte del tavolo, mai sulla mia',
      (tester) async {
    final inviati = <String>[];
    final args = <Map<String, dynamic>?>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'voto',
          testo: 'Rosso',
          tavolo: const [3, 9, 14],
          mano: const [7, 11, 22],
          scelta: 9,
          puoiVotare: true,
          carteVotabili: const [3, 14],
        ),
        onIntent: (n, a) {
          inviati.add(n);
          args.add(a);
        },
      ),
    );
    expect(find.text('Vota la carta che credi del narratore'), findsOneWidget);
    expect(find.text('Sul tavolo: 3 carte coperte'), findsOneWidget);
    expect(find.byKey(const ValueKey('dixit-voto-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('dixit-voto-14')), findsOneWidget);
    expect(find.byKey(const ValueKey('dixit-voto-9')), findsNothing);
    expect(find.text('Carta 2 · tua'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dixit-voto-3')));
    await _settle(tester);
    expect(inviati, ['voto']);
    expect(args.single, {'carta': 3});
    expect(tester.takeException(), isNull);
  });

  testWidgets('il narratore non vede pulsanti di voto', (tester) async {
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'voto',
          testo: 'Rosso',
          tavolo: const [3, 9, 14],
          scelta: 3,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('dixit-voto-3')), findsNothing);
    expect(find.byKey(const ValueKey('dixit-voto-9')), findsNothing);
    expect(find.byKey(const ValueKey('dixit-voto-14')), findsNothing);
    expect(find.text('Carta 1 · tua'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('risultato: si scoprono le carte e si conta il round',
      (tester) async {
    final inviati = <String>[];
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'risultato',
          testo: 'Rosso',
          tavolo: const [3, 9, 14],
          rivelazione: _rivelazione(),
        ),
        onIntent: (n, a) => inviati.add(n),
      ),
    );
    expect(find.text('Round 1 — il verdetto'), findsOneWidget);
    expect(find.textContaining('Qualcuno ha indovinato'), findsOneWidget);
    expect(find.text('Le carte del round'), findsOneWidget);
    expect(find.textContaining('Anna · narratore'), findsOneWidget);
    expect(find.text('Carta 1: Anna (narratore)'), findsOneWidget);
    expect(find.text('Carta 2: Bruno'), findsOneWidget);
    expect(find.text('Chi ha votato cosa'), findsOneWidget);
    expect(find.textContaining('Anna +3'), findsOneWidget);
    expect(find.textContaining('Bruno +5'), findsOneWidget);
    // il coperchio ha lasciato il posto all'illustrazione
    expect(find.byKey(const ValueKey('dixit-tavolo-3-su')), findsOneWidget);
    await tester.tap(find.text('Prossimo round'));
    await _settle(tester);
    expect(inviati, ['prossimo']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fine partita: tripudio, classifica e nuova partita',
      (tester) async {
    var ricominciata = false;
    await _pump(
      tester,
      _ctx(
        _view(
          over: true,
          narratore: 'b',
          testo: 'Rosso',
          tavolo: const [3, 9],
          rivelazione: _rivelazione(),
          result: {
            'vincitore': 'b',
            'nome': 'Bruno',
            'punti': 20,
            'classifica': [
              {'seat': 'b', 'nome': 'Bruno', 'punti': 20},
              {'seat': 'a', 'nome': 'Anna', 'punti': 11},
              {'seat': 'c', 'nome': 'Ciro', 'punti': 4},
            ],
          },
        ),
        onRestart: () => ricominciata = true,
      ),
    );
    expect(find.text('Bruno vince la partita!'), findsOneWidget);
    expect(find.text('20 punti'), findsWidgets);
    expect(find.text('1°'), findsOneWidget);
    expect(find.text('2°'), findsOneWidget);
    expect(find.byKey(const Key('dixit-restart')), findsOneWidget);
    await tester.tap(find.text('Nuova partita'));
    await _settle(tester);
    expect(ricominciata, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tavolo vuoto e mano vuota non rompono il layout', (tester) async {
    await _pump(
      tester,
      _ctx(_view(sub: 'racconto', narratore: 'b', mano: const [])),
    );
    expect(find.text('Il tavolo è vuoto'), findsOneWidget);
    expect(find.text('Non hai più carte in mano'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le sei carte in mano restano dentro lo schermo', (tester) async {
    await _pump(
      tester,
      _ctx(
        _view(
          sub: 'scelta',
          testo: 'Rosso',
          mano: const [0, 5, 12, 18, 27, 35],
          puoiScegliere: true,
        ),
      ),
    );
    for (final id in [0, 5, 12, 18, 27, 35]) {
      expect(find.byKey(ValueKey('dixit-mano-$id')), findsOneWidget);
    }
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('il percorso dell\'illustrazione segue l\'indice della carta',
      (tester) async {
    expect(dixitCardAsset(0), 'assets/dixit/card_00.png');
    expect(dixitCardAsset(7), 'assets/dixit/card_07.png');
    expect(dixitCardAsset(35), 'assets/dixit/card_35.png');
    expect(kDixitCarteTotali, 36);
  });
}
