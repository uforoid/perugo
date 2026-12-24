import 'dart:math';

import 'party_game.dart';

/// Creates an empty table for a game. The host fills it with seats.
typedef PartyGameFactory = PartyGame Function(Random rng);

/// Catalogue entry: what the app and the server need to know about a game.
class GameInfo {
  const GameInfo({
    required this.id,
    required this.title,
    required this.tagline,
    required this.minPlayers,
    required this.maxPlayers,
    required this.accent,
    required this.artAsset,
    required this.rules,
    required this.create,
  });

  final String id;
  final String title;

  /// One-line pitch shown on the game card.
  final String tagline;

  final int minPlayers;
  final int maxPlayers;

  /// Accent colour (0xFFRRGGBB) used for gradients and highlights.
  final int accent;

  /// Asset path of the stylised illustration, e.g. 'assets/games/skull.png'.
  final String artAsset;

  /// Rules + tutorial as markdown (#, ##, -, 1., **bold**).
  final String rules;

  final PartyGameFactory create;
}
