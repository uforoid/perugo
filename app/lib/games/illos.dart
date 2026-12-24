import 'package:flutter/material.dart';

/// Little drawn "what the table looks like" mocks, one per game. They take no
/// space in the bundle, stay sharp at any size, and give the tutorial pictures
/// that actually explain the game instead of decorating it.
Widget gameIllo(String gameId, Color accent, {double height = 132}) {
  final child = switch (gameId) {
    'perudo' => _DiceMock(accent: accent),
    'skull' => _SkullMock(accent: accent),
    'coup' => _CoupMock(accent: accent),
    'loveletter' => _LetterMock(accent: accent),
    'hanabi' => _HanabiMock(accent: accent),
    'spyfall' => _SpyMock(accent: accent),
    'onuw' => _MoonMock(accent: accent),
    'avalon' => _MissionsMock(accent: accent),
    'secret_hitler' => _TracksMock(accent: accent),
    'wavelength' => _DialMock(accent: accent),
    'codenames' => _GridMock(accent: accent),
    'dixit' => _DixitMock(accent: accent),
    _ => const SizedBox.shrink(),
  };
  return SizedBox(height: height, child: Center(child: child));
}

BoxDecoration _tile(Color c, {double radius = 12, bool glow = false}) =>
    BoxDecoration(
      color: c.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: c.withValues(alpha: 0.75)),
      boxShadow: glow
          ? [BoxShadow(color: c.withValues(alpha: 0.35), blurRadius: 14)]
          : null,
    );

/// Perudo: three dice and a bid.
class _DiceMock extends StatelessWidget {
  const _DiceMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _Die(value: 2, accent: accent),
        const SizedBox(width: 8),
        _Die(value: 5, accent: accent),
        const SizedBox(width: 8),
        _Die(value: 1, accent: Colors.amber, wild: true),
        const SizedBox(width: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: _tile(accent, radius: 30),
          child: const Text('4 × 3',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        ),
      ],
    );
  }
}

/// A die drawn with pips (the Unicode die glyphs are missing on many phones).
class _Die extends StatelessWidget {
  const _Die({required this.value, required this.accent, this.wild = false});

  final int value;
  final Color accent;
  final bool wild;

  static const _pips = <int, Set<int>>{
    1: {4},
    2: {0, 8},
    3: {0, 4, 8},
    4: {0, 2, 6, 8},
    5: {0, 2, 4, 6, 8},
    6: {0, 2, 3, 5, 6, 8},
  };

  @override
  Widget build(BuildContext context) {
    final on = _pips[value] ?? const <int>{};
    return Container(
      width: 52,
      height: 52,
      padding: const EdgeInsets.all(7),
      decoration: _tile(accent, radius: 12, glow: wild),
      child: GridView.count(
        crossAxisCount: 3,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 3,
        crossAxisSpacing: 3,
        children: [
          for (var i = 0; i < 9; i++)
            i == 4 && wild
                ? const Text('★',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, height: 1.1))
                : DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on.contains(i) ? Colors.white : Colors.transparent,
                    ),
                  ),
        ],
      ),
    );
  }
}

/// Skull: coasters on the table, one of them a skull.
class _SkullMock extends StatelessWidget {
  const _SkullMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget coaster(String? face, {bool mine = false}) => Container(
          width: 54,
          height: 54,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          decoration: _tile(
            face == 'skull' ? Colors.redAccent : accent,
            glow: mine,
          ),
          alignment: Alignment.center,
          child: Text(
            face ?? '●',
            style: TextStyle(
              fontSize: face == null ? 16 : 26,
              color: face == null ? Colors.white30 : null,
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            coaster(null, mine: true),
            coaster(null),
            coaster(null),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            coaster('🌹'),
            coaster('💀'),
          ],
        ),
      ],
    );
  }
}

/// Coup: two hidden roles and a pile of coins.
class _CoupMock extends StatelessWidget {
  const _CoupMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget card(String role, String emoji) => Container(
          width: 78,
          height: 96,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: _tile(accent),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(height: 4),
              Text(role,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w800)),
            ],
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [card('Duca', '🎩'), card('Killer', '🗡️')],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 4; i++)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: Text('🪙', style: TextStyle(fontSize: 16)),
              ),
            const SizedBox(width: 8),
            const Text('2 monete',
                style: TextStyle(fontSize: 12, color: Colors.white60)),
          ],
        ),
      ],
    );
  }
}

/// Love Letter: one card in hand and the deck.
class _LetterMock extends StatelessWidget {
  const _LetterMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget card(String n, String name, {bool back = false}) => Container(
          width: 60,
          height: 84,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          decoration: _tile(back ? Colors.white24 : accent, glow: !back),
          alignment: Alignment.center,
          child: back
              ? const Text('✉️', style: TextStyle(fontSize: 22))
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(n,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w900)),
                    Text(name,
                        style: const TextStyle(
                            fontSize: 9, fontWeight: FontWeight.w700)),
                  ],
                ),
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        card('7', 'Contessa'),
        card('8', 'Principessa'),
        card('', '', back: true),
        card('', '', back: true),
      ],
    );
  }
}

/// Hanabi: five fireworks, each waiting for its next number.
class _HanabiMock extends StatelessWidget {
  const _HanabiMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    const piles = [
      ('🔴', '3'),
      ('🟡', '2'),
      ('🟢', '4'),
      ('🔵', '1'),
      ('⚪', '5'),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final p in piles)
          Container(
            width: 44,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: _tile(accent, radius: 10),
            child: Column(
              children: [
                Text(p.$1, style: const TextStyle(fontSize: 18)),
                const SizedBox(height: 4),
                Text(p.$2,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 16)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Spyfall: everybody gets the place, one gets nothing.
class _SpyMock extends StatelessWidget {
  const _SpyMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget card(String emoji, String label, {bool spy = false}) => Container(
          width: 92,
          height: 100,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: _tile(spy ? Colors.redAccent : accent, glow: true),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(height: 4),
              Text(label,
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w800)),
            ],
          ),
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        card('🏥', 'OSPEDALE'),
        card('🏥', 'OSPEDALE'),
        card('🕵️', 'SEI LA SPIA', spy: true),
      ],
    );
  }
}

/// ONUW: night falls, cards get swapped, one vote.
class _MoonMock extends StatelessWidget {
  const _MoonMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget step(String emoji, String label) => Column(
          children: [
            Container(
              width: 54,
              height: 54,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: _tile(accent),
              alignment: Alignment.center,
              child: Text(emoji, style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ],
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        step('🌙', 'notte'),
        const Icon(Icons.arrow_forward, size: 16, color: Colors.white24),
        step('🐺', 'lupi'),
        const Icon(Icons.arrow_forward, size: 16, color: Colors.white24),
        step('🗳️', 'voto'),
      ],
    );
  }
}

/// Avalon: the five mission markers.
class _MissionsMock extends StatelessWidget {
  const _MissionsMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    const done = ['✔', '✔', '✖', '✔', ''];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final d in done)
              Container(
                width: 46,
                height: 46,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: _tile(
                  d == '✖'
                      ? Colors.redAccent
                      : (d == '✔' ? accent : Colors.white24),
                  glow: d == '✔',
                ),
                alignment: Alignment.center,
                child: Text(d,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w900)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text('3 riuscite → vincono i buoni',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
      ],
    );
  }
}

/// Secret Hitler: the two policy tracks.
class _TracksMock extends StatelessWidget {
  const _TracksMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget track(String label, int total, int filled, Color color) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 62,
              child: Text(label,
                  style: const TextStyle(fontSize: 11, color: Colors.white70)),
            ),
            for (var i = 0; i < total; i++)
              Container(
                width: 20,
                height: 20,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: i < filled
                      ? color.withValues(alpha: 0.85)
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
              ),
          ],
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        track('liberali', 5, 3, Colors.lightBlueAccent),
        const SizedBox(height: 8),
        track('fascisti', 6, 4, Colors.redAccent),
      ],
    );
  }
}

/// Wavelength: the dial and the hidden target.
class _DialMock extends StatelessWidget {
  const _DialMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 230,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Sovrastimato',
                  style: TextStyle(fontSize: 10, color: Colors.white60)),
              Text('Sottostimato',
                  style: TextStyle(fontSize: 10, color: Colors.white60)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 230,
          height: 34,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(colors: [
                    accent.withValues(alpha: 0.25),
                    accent.withValues(alpha: 0.9),
                    accent.withValues(alpha: 0.25),
                  ]),
                ),
              ),
              // hidden target wedge
              Positioned(
                left: 130,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.35),
                    border: Border.all(color: Colors.amber, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              // the team's guess
              Positioned(
                left: 96,
                child: Container(
                  width: 4,
                  height: 34,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text('la squadra deve indovinare la zona',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
      ],
    );
  }
}

/// Codenames: a small grid with the key colours.
class _GridMock extends StatelessWidget {
  const _GridMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    const key = [
      'b',
      'r',
      'n',
      'b',
      'b',
      'n',
      'b',
      'a',
      'r',
      'n',
      'r',
      'b',
      'n',
      'b',
      'r',
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 5,
          runSpacing: 5,
          children: [
            for (final k in key)
              Container(
                width: 38,
                height: 26,
                decoration: _tile(
                  switch (k) {
                    'b' => Colors.lightBlueAccent,
                    'r' => Colors.redAccent,
                    'a' => Colors.black,
                    _ => Colors.white38,
                  },
                  radius: 6,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('solo i capitani vedono i colori',
            style: TextStyle(fontSize: 12, color: Colors.white60)),
      ],
    );
  }
}

/// Dixit: a fan of strange cards and the storyteller's clue.
class _DixitMock extends StatelessWidget {
  const _DixitMock({required this.accent});
  final Color accent;

  @override
  Widget build(BuildContext context) {
    Widget card(int i, double angle) => Transform.rotate(
          angle: angle,
          child: Container(
            width: 56,
            height: 78,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: _tile(accent, radius: 10, glow: i == 1),
            alignment: Alignment.center,
            child: Text(
              const ['🌙', '🐋', '🔑', '🎠', '🚪'][i],
              style: const TextStyle(fontSize: 22),
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: _tile(accent, radius: 20),
          child: const Text('«il pesce che sogna»',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            card(0, -0.18),
            card(1, -0.08),
            card(2, 0.0),
            card(3, 0.08),
            card(4, 0.18),
          ],
        ),
        const SizedBox(height: 8),
        const Text('una frase, tante carte: quale ha ispirato il narratore?',
            style: TextStyle(fontSize: 11, color: Colors.white60)),
      ],
    );
  }
}
