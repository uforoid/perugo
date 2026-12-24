import 'package:game_skull/rules.dart';
import 'package:game_skull/skull.dart';
import 'package:party_engine/party_engine.dart';

/// Every game the app and the room server can run, keyed by game id.
///
/// Adding a game = one rules package + one entry here + one view widget in the
/// app. The transport (LAN + online) needs no change at all.
final Map<String, GameInfo> partyCatalog = {
  'skull': GameInfo(
    id: 'skull',
    title: 'Skull & Roses',
    tagline: 'Tre fiori e un teschio: bluffa o vinci il round.',
    minPlayers: 3,
    maxPlayers: 6,
    accent: 0xFFC2185B,
    artAsset: 'assets/games/skull.png',
    rules: skullRules,
    create: (rng) => SkullGame(seats: [], rng: rng),
  ),
};

/// The catalogue in display order.
List<GameInfo> get partyGames => partyCatalog.values.toList(growable: false);
