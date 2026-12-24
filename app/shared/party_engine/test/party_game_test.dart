import 'dart:math';

import 'package:party_engine/party_engine.dart';
import 'package:test/test.dart';

/// Minimal game: the base class does the seating, this only plays along.
class _EchoGame extends PartyGame {
  _EchoGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'echo', seats: seats, rng: rng);

  int deals = 0;
  String? turn;

  @override
  String get title => 'Echo';
  @override
  int get minPlayers => 2;
  @override
  int get maxPlayers => 3;

  @override
  void deal() {
    deals++;
    phase = PartyPhase.playing;
    turn = seats.first.id;
  }

  @override
  String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) {
    if (phase != PartyPhase.playing) return 'La partita non è ancora iniziata';
    if (playerId != turn) return 'Non è il tuo turno';
    if (name != 'passa') return 'Azione sconosciuta';
    final i = seats.indexWhere((s) => s.id == playerId);
    turn = seats[(i + 1) % seats.length].id;
    return null;
  }

  @override
  Map<String, dynamic> publicView() => {'turn': turn, 'deals': deals};

  @override
  Map<String, dynamic> privateView(String playerId) => {'you': playerId};
}

_EchoGame _table() => _EchoGame(seats: [], rng: Random(1));

void main() {
  group('seating', () {
    test('adds players up to maxPlayers and refuses duplicates', () {
      final g = _table();
      expect(g.addPlayer('a', 'Anna'), isTrue);
      expect(g.addPlayer('a', 'Anna'), isFalse, reason: 'same id');
      expect(g.addPlayer('b', 'Bruno'), isTrue);
      expect(g.addPlayer('c', 'Carla'), isTrue);
      expect(g.addPlayer('d', 'Dario'), isFalse, reason: 'table is full');
      expect(g.seats.length, 3);
      expect(g.seat('b')!.name, 'Bruno');
    });

    test('an empty name becomes a placeholder, names are trimmed', () {
      final g = _table();
      g.addPlayer('a', '   ');
      g.addPlayer('b', '  Bruno  ');
      expect(g.seat('a')!.name, 'Giocatore');
      expect(g.seat('b')!.name, 'Bruno');
    });

    test('canJoin and canStart follow the player range', () {
      final g = _table();
      expect(g.canJoin, isTrue);
      expect(g.canStart, isFalse, reason: 'nobody seated yet');
      g.addPlayer('a', 'Anna');
      expect(g.canStart, isFalse, reason: 'below minPlayers');
      g.addPlayer('b', 'Bruno');
      expect(g.canStart, isTrue);
      g.addPlayer('c', 'Carla');
      expect(g.canStart, isTrue);
      expect(g.canJoin, isFalse, reason: 'at maxPlayers');
    });

    test('removePlayer works in the lobby and is refused mid-match', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno');
      g.removePlayer('b');
      expect(g.seats.length, 1);
      g.addPlayer('b', 'Bruno');
      g.deal();
      g.removePlayer('b');
      expect(g.seats.length, 2, reason: 'a match cannot lose a seat this way');
    });

    test('disconnect keeps the seat, reconnect takes it back, eliminate marks '
        'the seat out', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno')
        ..deal();
      g.disconnectPlayer('b');
      expect(g.seat('b')!.connected, isFalse);
      expect(g.seat('b')!.out, isFalse);
      expect(g.reconnectPlayer('b'), isTrue);
      expect(g.seat('b')!.connected, isTrue);

      g.eliminate('b');
      expect(g.seat('b')!.out, isTrue);
      expect(g.active.map((s) => s.id), ['a']);
      expect(g.reconnectPlayer('nessuno'), isFalse);
    });

    test('kickPlayer drops a ghost seat and prune removes out+offline seats', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno')
        ..deal();
      g.eliminate('b');
      g.prune();
      expect(g.seats.length, 2, reason: 'still connected');

      g.disconnectPlayer('b');
      g.prune();
      expect(g.seats.map((s) => s.id), ['a']);

      g.kickPlayer('a');
      expect(g.seats, isEmpty);
    });

    test('othersThan lists every other seat', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno')
        ..addPlayer('c', 'Carla');
      expect(g.othersThan('b').map((s) => s.id), ['a', 'c']);
    });
  });

  group('match lifecycle', () {
    test('deal switches to playing and is re-runnable for a rematch', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno');
      expect(g.phase, PartyPhase.lobby);
      expect(g.isOver, isFalse);
      g.deal();
      expect(g.phase, PartyPhase.playing);
      expect(g.deals, 1);
      g.addPlayer('c', 'Carla');
      expect(g.addPlayer('c', 'Carla'), isFalse);
      g.deal();
      expect(g.deals, 2);
      expect(g.phase, PartyPhase.playing);
    });

    test('intents are validated by the game and never throw', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno');
      expect(g.intent('a', 'passa'), 'La partita non è ancora iniziata');
      g.deal();
      expect(g.intent('b', 'passa'), 'Non è il tuo turno');
      expect(g.intent('a', 'boh'), 'Azione sconosciuta');
      expect(g.intent('a', 'passa'), isNull);
    });

    test('clock games are opt-in', () {
      final g = _table();
      expect(g.usesClock, isFalse);
      g.tick(const Duration(seconds: 1)); // must not throw
    });
  });

  group('view shape', () {
    test('viewFor carries the keys every view relies on', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno');
      final v = g.viewFor('a');
      expect(v['gameId'], 'echo');
      expect(v['phase'], 'lobby');
      expect(v['phaseName'], 'lobby');
      expect(v['you'], 'a');
      expect(v['seats'], hasLength(2));
      expect(v['public'], isA<Map>());
      expect(v['me'], {'you': 'a'});
      expect(v['minPlayers'], 2);
      expect(v['maxPlayers'], 3);
      expect(v['canStart'], isTrue);
      expect(v['canJoin'], isTrue);
    });

    test('each player gets their own private slice', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno')
        ..deal();
      expect(g.viewFor('a')['me'], {'you': 'a'});
      expect(g.viewFor('b')['me'], {'you': 'b'});
      expect(g.viewFor('a')['public'], g.viewFor('b')['public']);
    });

    test('phaseName follows the game once it has its own sub-phases', () {
      final g = _table()
        ..addPlayer('a', 'Anna')
        ..addPlayer('b', 'Bruno')
        ..deal();
      expect(g.viewFor('a')['phaseName'], 'playing');
    });
  });
}
