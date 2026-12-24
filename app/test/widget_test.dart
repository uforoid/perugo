import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perudo_engine/perudo_engine.dart';
import 'package:perudo_lan/net/session.dart';
import 'package:perudo_lan/screens/game_screen.dart';
import 'package:perudo_lan/screens/home_screen.dart';
import 'package:perudo_lan/screens/online_screen.dart';
import 'package:perudo_lan/games/perudo_entry.dart';
import 'package:perudo_lan/screens/tutorial_screen.dart';

/// In-memory session so the UI can be tested without sockets.
class FakeSession extends Session {
  FakeSession(this.game, this.myId, {this.roomCode, bool owner = true})
      : _owner = owner;

  @override
  final PerudoGame game;

  @override
  final String myId;

  String? _err;

  /// Online test knob: null = LAN, a code = online room.
  @override
  final String? roomCode;

  /// Online test knob: only the room owner may start the match.
  final bool _owner;

  bool startRequested = false;

  @override
  bool get isHost => true;

  @override
  bool get canStart => _owner;

  @override
  bool get canRestart => _owner;

  @override
  bool get canForceNext => true;

  @override
  bool get online => roomCode != null;

  @override
  void startGame() {
    startRequested = true;
    _changed();
  }

  @override
  Set<String> get readyIds => _ready;

  @override
  bool get reconnecting => false;

  final Set<String> _ready = {};

  @override
  String? get error => _err;

  void _changed() => notifyListeners();

  @override
  void placeBid(Bid bid) {
    _err = game.placeBid(myId, bid);
    _changed();
  }

  @override
  void callDudo() {
    _err = game.callDudo(myId);
    _changed();
  }

  @override
  void callCalza() {
    _err = game.callCalza(myId);
    _changed();
  }

  @override
  void ready() => _changed();

  @override
  void nextRound() {
    game.nextRound(Random(1));
    _changed();
  }

  @override
  void restart() {}

  @override
  void clearError() {
    _err = null;
    _changed();
  }
}

PerudoGame _gameWith({int players = 3, int seed = 5}) {
  final g = PerudoGame();
  for (var i = 0; i < players; i++) {
    g.addPlayer('p$i', 'Player $i');
  }
  g.startGame(Random(seed));
  return g;
}

void main() {
  testWidgets('home screen offers host/join/rules', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    expect(find.text('PerUgo'), findsOneWidget);
    expect(find.text('Crea una partita (host)'), findsOneWidget);
    expect(find.text('Cerca partite sulla rete'), findsOneWidget);
    expect(find.text('Gioca online'), findsOneWidget);
    expect(find.text('Come si gioca a PerUdo'), findsOneWidget);
  });

  testWidgets('online screen asks for a code and validates its length',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: OnlineScreen()));
    expect(find.text('Crea una stanza online'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Codice stanza'), findsOneWidget);
    // Too short: the join button stays disabled and nothing is sent.
    await tester.enterText(find.byType(TextField), 'KQ');
    await tester.pump();
    final join = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Entra nella stanza'));
    expect(join.onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'KQZF');
    await tester.pump();
    final joinNow = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Entra nella stanza'));
    expect(joinNow.onPressed, isNotNull);
  });

  testWidgets('online owner sees the room code and can start', (tester) async {
    final g = PerudoGame()..addPlayer('a', 'Ugo');
    g.addPlayer('b', 'Anna');
    final s = FakeSession(g, 'a', roomCode: 'KQZF');
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));

    expect(find.text('Codice stanza'), findsOneWidget);
    expect(find.text('KQZF'), findsOneWidget);
    await tester.tap(find.text('Inizia la partita'));
    await tester.pump();
    expect(s.startRequested, isTrue);
  });

  testWidgets('a guest in an online room cannot start the match',
      (tester) async {
    final g = PerudoGame()..addPlayer('a', 'Ugo');
    g.addPlayer('b', 'Anna');
    final s = FakeSession(g, 'b', roomCode: 'KQZF', owner: false);
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));

    expect(find.text('KQZF'), findsOneWidget, reason: 'guests see the code too');
    expect(find.text('Inizia la partita'), findsNothing);
    expect(find.textContaining('In attesa che'), findsOneWidget);
  });

  testWidgets('the PerUdo tutorial shows steps and the full rules on demand',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: TutorialScreen(info: perudoInfo)));
    await tester.pump(const Duration(seconds: 1));
    // the visual part: one sentence, numbered steps, tips
    expect(find.textContaining('Cinque dadi a testa'), findsWidgets);
    expect(find.text('Consigli'), findsOneWidget);
    // the long text is folded away behind "Regole complete"
    expect(find.text('Regole complete'), findsOneWidget);
    expect(find.text('Obiettivo'), findsNothing);
    await tester.tap(find.text('Regole complete'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Obiettivo'), findsOneWidget);
  });

  testWidgets('game screen shows my dice, the bid and my turn', (tester) async {
    final g = _gameWith();
    final me = g.currentPlayer!.id;
    final s = FakeSession(g, me);
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));

    expect(find.text('I tuoi dadi'), findsOneWidget);
    expect(find.text('Nessuna dichiarazione'), findsOneWidget);
    expect(find.text('Tocca a te!'), findsOneWidget);
    expect(find.text('Dubito!'), findsOneWidget);
    expect(find.text('Dichiara'), findsOneWidget);
    // A die widget per die of mine.
    expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'DieWidget'),
        findsNWidgets(g.dice[me]!.length));
  });

  testWidgets('tapping Dichiara opens the picker and places a legal bid',
      (tester) async {
    final g = _gameWith();
    final me = g.currentPlayer!.id;
    final s = FakeSession(g, me);
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));

    await tester.tap(find.text('Dichiara'));
    await tester.pumpAndSettle();
    expect(find.text('La tua dichiarazione'), findsOneWidget);

    // The confirm button starts from the smallest legal bid.
    final confirm = find.widgetWithText(FilledButton, 'Dichiara').last;
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(g.lastBid, isNotNull, reason: 'bid was not applied');
    expect(g.lastBidderId, me);
    // Turn passed on.
    expect(g.currentPlayer!.id, isNot(me));
  });

  testWidgets('a non-turn player sees the waiting state', (tester) async {
    final g = _gameWith();
    final me = g.players.last.id;
    final s = FakeSession(g, me);
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));
    expect(find.textContaining('Turno di'), findsOneWidget);
    expect(find.text('Dichiara'), findsNothing);
    expect(find.text('Dubito!'), findsNothing);
  });

  testWidgets('reveal screen shows the outcome and every die', (tester) async {
    final g = _gameWith();
    final me = g.currentPlayer!.id;
    final s = FakeSession(g, me);
    g.placeBid(me, const Bid(15, 6));
    g.callDudo(g.currentPlayer!.id);
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));
    expect(find.textContaining('Dichiarazione: 15 × 6'), findsOneWidget);
    expect(find.textContaining('−1 dado'), findsWidgets);
    expect(find.text('Continua'), findsWidgets);
    // Every player's dice are on screen now, as rolled (15 dice total).
    final rolled = g.reveal!.dice.values.expand((e) => e).length;
    expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'DieWidget'),
        findsNWidgets(rolled));
  });

  testWidgets('palifico round shows the banner', (tester) async {
    final g = _gameWith();
    g.palificoRound = true;
    final s = FakeSession(g, g.currentPlayer!.id);
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));
    expect(find.textContaining('Round PALIFICO'), findsOneWidget);
  });

  testWidgets('winner screen appears when the game is over', (tester) async {
    final g = _gameWith();
    g.winnerId = 'p1';
    g.phase = Phase.gameOver;
    final s = FakeSession(g, 'p0');
    await tester.pumpWidget(MaterialApp(home: GameScreen(session: s)));
    expect(find.text('Player 1 vince!'), findsOneWidget);
    expect(find.text('Nuova partita'), findsOneWidget);
  });
}
