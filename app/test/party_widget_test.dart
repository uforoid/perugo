import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_catalog/party_catalog.dart';
import 'package:perudo_lan/games/game_ctx.dart';
import 'package:perudo_lan/games/skull_view.dart';
import 'package:perudo_lan/screens/party_home_screen.dart';
import 'package:perudo_lan/screens/tutorial_screen.dart';

GameCtx _ctx({
  String phaseName = 'placing',
  String? turn = 'a',
  void Function(String)? onIntent,
}) {
  return GameCtx(
    info: partyCatalog['skull']!,
    myId: 'a',
    ownerId: null,
    onIntent: (name, [args]) => onIntent?.call(name),
    onStart: () {},
    onRestart: () {},
    view: {
      'gameId': 'skull',
      'phase': 'playing',
      'phaseName': phaseName,
      'you': 'a',
      'minPlayers': 3,
      'maxPlayers': 6,
      'canStart': false,
      'canJoin': false,
      'seats': [
        {'id': 'a', 'name': 'Anna', 'connected': true, 'out': false, 'score': 0},
        {'id': 'b', 'name': 'Bruno', 'connected': true, 'out': false, 'score': 0},
        {'id': 'c', 'name': 'Ciro', 'connected': true, 'out': false, 'score': 0},
      ],
      'public': {
        'round': 1,
        'starter': 'a',
        'turn': turn,
        'bidder': null,
        'bid': 0,
        'passed': const <String>[],
        'flipped': 0,
        'tableCount': 1,
        'pointsToWin': 2,
        'pile': [
          {'id': 'a:f1', 'owner': 'a', 'revealed': false},
        ],
        'lastResult': null,
        'players': [
          {
            'id': 'a',
            'name': 'Anna',
            'connected': true,
            'out': false,
            'points': 0,
            'onTable': 1,
            'inHand': 3,
            'lost': 0
          },
          {
            'id': 'b',
            'name': 'Bruno',
            'connected': true,
            'out': false,
            'points': 0,
            'onTable': 0,
            'inHand': 4,
            'lost': 0
          },
          {
            'id': 'c',
            'name': 'Ciro',
            'connected': true,
            'out': false,
            'points': 0,
            'onTable': 0,
            'inHand': 4,
            'lost': 0
          },
        ],
      },
      'me': {
        'discs': [
          {'id': 'a:f1', 'face': 'flower', 'onTable': true, 'revealed': false},
          {'id': 'a:f2', 'face': 'flower', 'onTable': false, 'revealed': false},
          {'id': 'a:f3', 'face': 'flower', 'onTable': false, 'revealed': false},
          {'id': 'a:s1', 'face': 'skull', 'onTable': false, 'revealed': false},
        ],
      },
    },
  );
}

void main() {
  group('sala giochi', () {
    testWidgets('the game wall lists every game of the catalogue', (tester) async {
      // A tall surface: the wall is a lazy grid, the cards below the fold are
      // not built until they come into view.
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: PartyHomeScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      for (final game in partyGames) {
        expect(find.text(game.title), findsWidgets,
            reason: '${game.id} should be on the wall');
      }
      expect(partyGames.length, greaterThanOrEqualTo(1));
    });

    testWidgets('the tutorial is visual: steps, tips, board mock, full rules',
        (tester) async {
      final info = partyCatalog['skull']!;
      tester.view.physicalSize = const Size(900, 2200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: TutorialScreen(info: info)));
      // let the staggered step cards finish their entrance animations
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('Skull & Roses'), findsWidgets);
      // the section header and the AppBar title share the same wording
      expect(find.text('Come si gioca'), findsNWidgets(2));
      expect(find.text('Quattro dischi a testa'), findsOneWidget);
      expect(find.text('Consigli'), findsOneWidget);
      expect(find.text("Com'è fatto il tavolo"), findsOneWidget);
      expect(find.text('Lo sapevi?'), findsOneWidget);
      expect(find.text('Regole complete'), findsOneWidget);
    });
  });

  group('SkullView', () {
    testWidgets('shows the turn banner and my coasters', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SkullView(c: _ctx())),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Tocca a te: posa o offri'), findsOneWidget);
      expect(find.textContaining('Round 1'), findsOneWidget);
      expect(find.text('Anna'), findsWidgets);
      // four coasters in my hand block (1 on the table + 3 in hand)
      expect(find.byType(Coaster), findsNWidgets(5));
    });

    testWidgets('tapping a coaster sends the place intent', (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SkullView(c: _ctx(onIntent: (name) => sent.add(name)))),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      // The tappable ones are the 3 coasters still in hand.
      final coasters = find.byType(Coaster);
      expect(coasters, findsNWidgets(5));
      await tester.tap(coasters.at(2));
      await tester.pump(const Duration(milliseconds: 100));
      expect(sent, contains('place'));
    });

    testWidgets('offers the legal bids when it is my turn', (tester) async {
      final sent = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SkullView(c: _ctx(onIntent: (name) => sent.add(name)))),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Offri 1'), findsOneWidget);
      await tester.tap(find.text('Offri 1'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(sent, contains('bid'));
    });

    testWidgets('a guest turn shows who is playing instead of my controls',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SkullView(c: _ctx(turn: 'b'))),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Tocca a Bruno'), findsOneWidget);
      expect(find.text('Offri 1'), findsNothing);
    });
  });
}
