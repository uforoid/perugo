# How to add a game to the collection

Everything below is already in place and proven with **Skull & Roses**. Adding a
game means writing one rules package, one view widget, one catalogue entry and
one registry line. The transport (LAN hotspot + online rooms) needs **no change
at all**: it only ever talks to `PartyGame`.

Read `shared/games/skull/lib/skull.dart` as the reference implementation and
`lib/games/skull_view.dart` as the reference UI before writing anything.

## 1. The rules package

```
shared/games/<id>/
  pubspec.yaml            name: game_<id>, dependencies: party_engine, party_net (dev: test, lints)
  lib/<id>.dart           the game class
  lib/rules.dart          const String <id>Rules = r'''…'''  (markdown, Italian)
  test/<id>_test.dart     the test suite
  tool/<id>_bot.dart      optional: drives a match from the terminal
```

`pubspec.yaml` template:

```yaml
name: game_<id>
description: <Title> rules for the party-game collection.
version: 1.0.0
publish_to: none

environment:
  sdk: '>=3.0.0 <4.0.0'

dependencies:
  party_engine:
    path: ../../party_engine
  party_net:
    path: ../../party_net

dev_dependencies:
  lints: ^6.1.0
  test: ^1.25.0
```

The game class extends `PartyGame` (see `shared/party_engine/lib/src/party_game.dart`):

```dart
class CoupGame extends PartyGame {
  CoupGame({required List<PartySeat> seats, required Random rng})
      : super(gameId: 'coup', seats: seats, rng: rng);

  @override String get title => 'Coup';
  @override int get minPlayers => 2;
  @override int get maxPlayers => 6;
  @override String get phaseName => phase == PartyPhase.playing ? sub : phase.name;

  @override void deal() { ... }                       // start/restart a match
  @override String? intent(String playerId, String name,
      [Map<String, dynamic> args = const {}]) { ... }  // return an Italian error or null
  @override Map<String, dynamic> publicView() { ... } // what everybody may see
  @override Map<String, dynamic> privateView(String playerId) { ... } // only for that player
}
```

Hard rules:

* **Never throw from `intent`.** Validate and return an Italian message
  (`'Non è il tuo turno'`, `'Carte insufficienti'`, …). The host forwards the
  string to the phone that sent it.
* **`publicView()` must not leak secrets.** A view of player A must never
  contain another player's hidden card/role/vote. Test it (`test/...`): encode
  the public view to JSON and assert the secret value does not appear, and
  assert the count of `"face"`/`"role"`/`"card"` occurrences in
  `viewFor(player)` equals only that player's own secrets.
* **Round/match end**: set `phase = PartyPhase.over` when the match is decided,
  keep the final result in `publicView()` under `'result'`.
* **`deal()` must be re-runnable** (rematch): reset everything and set
  `phase = PartyPhase.playing`.
* Timed games: `bool get usesClock => true` and implement `void tick(Duration)`;
  the host calls it once per second while the match runs. Keep the clock in the
  state (e.g. `timeLeft`) so the UI just renders it.
* Intents are `name` + optional args map, e.g.
  `client.intent('play', {'card': 'guard', 'target': seatId})`.
  Use plain JSON types (String/int/bool/List/Map) only.
* Three takeovers to support because the host asks for them: `next`/`restart`
  are **not** your job (`next` is free-form per game, `restart` is handled by the
  host calling `deal()` again). If a round needs a "continue", define your own
  intent (Skull uses `next`).

## 1b. Two rules every engine must satisfy (learned the hard way)

**`eliminate(playerId)` must repair the phase.** The host eliminates a seat 45 s
after its phone drops. If the seat holding the turn, the role or a pending vote
is the one that vanished, the match freezes: nobody alive has a legal move and
the table keeps broadcasting. So every engine overrides `eliminate`:

```dart
@override
void eliminate(String playerId) {
  super.eliminate(playerId);
  // drop the seat from every awaited set, hand over any role/turn it held,
  // re-run the phase completion check, end the match if nobody is left
}
```

Write the regression test with it: seat `minPlayers` players, `deal()`, drive
the game to the phase under test, `eliminate` the seat that matters, then assert
that some **live** seat still has an intent returning `null` (or that the match
reached `PartyPhase.over`).

**Ids must not carry information.** A piece/card id travels in `publicView()`,
so it can never encode a face, a role or a secret (Skull named its coasters
`p0:f1..:s1` and leaked the skull). Use an opaque counter handed out after the
shuffle, and assert that the serialised public view does not contain the secret.

**`intent()` must survive hostile types.** `args` come straight from the network:
before `num` → `int`, check `isFinite` and that it is a whole number; never cast
with `as String`/`as int` an argument a client controls — stringify it and
validate. A raw Dart exception in the response is both a crash and a leak: the
hosts answer with a generic Italian message and log the real one.

## 2. The view widget

`app/lib/games/<id>_view.dart`:

```dart
import 'package:flutter/material.dart';
import 'game_ctx.dart';
import 'kit.dart';

class CoupView extends StatelessWidget {
  const CoupView({super.key, required this.c});
  final GameCtx c;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(c.info);
    return PartyBackground(
      accent: accent,
      child: Column(children: [ ... ]),
    );
  }
}
```

* `c.pub` = public view, `c.me` = my private view, `c.seats` = seats,
  `c.myId`, `c.isMe(id)`, `c.nameOf(id)`, `c.phase`, `c.phaseName`,
  `c.isOver`, `c.isHostPhone`.
* Act with `c.onIntent('name', {...})`. Never keep game state in the widget —
  it is rebuilt from the server view on every change.
* Start a new match with `c.onRestart()` (only show that button when
  `c.isHostPhone || c.ownerId == null || c.ownerId == c.myId`).
* Available widgets in `kit.dart`: `PartyBackground`, `GlassCard`,
  `PartyButton` (+ `PartyButtonTone.ghost`), `SeatPill`, `TurnBanner`,
  `ShakeWidget`, `FlipIn`, `WinBurst`, `RulesContent`, `PartyStyle.accent/dark/light`.
* **Animations are expected**: use `FlipIn` for revealed cards, `TurnBanner` for
  the turn, `AnimatedSwitcher`/`AnimatedOpacity`/`AnimatedScale` for transitions,
  `WinBurst` on victory, and a subtle pulse for anything tappable. Keep them
  cheap (no `repeat()` except pulses).
* **Art**: the card cover is `assets/games/<id>.png` (already generated). Use
  `Image.asset('assets/games/<id>.png', errorBuilder: ...)` if you want it in
  the view; always give an `errorBuilder` fallback (to build without assets).
* All player-facing text in **Italian**, same register as Skull
  ("Tocca a te", "Non è il tuo turno", "Aspetto gli altri giocatori…").
* Screen layout: `Column` with the table/board in an `Expanded(child:
  SingleChildScrollView(...))` and the actions in a bottom padding block, like
  `skull_view.dart`. It must not overflow on a 720×1280 phone.

Then I wire it myself in two places (do **not** edit them):
`shared/party_catalog/lib/party_catalog.dart` (catalogue entry, `rules:` text
from `lib/rules.dart`, `accent:`, `artAsset: 'assets/games/<id>.png'`) and
`lib/games/registry.dart` (`'<id>': (ctx) => <Id>View(c: ctx)`).

## 3. Rules text

`lib/rules.dart` holds a `const String <id>Rules = r'''…'''` with the markdown
subset the app renders: `# Title`, `## Section`, `- bullet`, `1. step`,
`**bold**`, blank line between blocks. Structure it as:

```
# <Title>

One paragraph: what the game is, players, how you win.

## Come si gioca
1. …
2. …

## Dettagli che contano
- …

## Consigli
- …
```

Write it as a **tutorial**: numbered turns, what each action does, and the edge
cases a first-time player would get wrong. Italian.

## 4. Tests

`dart test` inside the package must pass and cover at least:

1. `deal()` sets up the expected state (counts, whose turn, phases).
2. Every intent rejects out-of-turn / illegal moves with a message.
3. One complete round/match played to `phase == PartyPhase.over`, asserting the
   winner is the right one.
4. **Secrecy**: no other player's hidden information appears in a player's view
   (see above).
5. Any special rule of the game (blocking, challenges, night order, voting…).

## 5. Commands

```bash
export PATH=/root/tools/flutter/bin:$PATH
cd /root/perudo/app/shared/games/<id>
dart pub get
dart analyze            # must be clean
dart test               # must be all green
cd /root/perudo/app
flutter analyze lib/games/<id>_view.dart   # must be clean (infos about
                                           # package:flutter/material.dart are
                                           # pre-existing noise, ignore them)
```

`tools/screenshot_flow.sh` is not needed: correctness is verified by the test
suite, the host/transport tests (`shared/party_net/test/`) and the app build.
