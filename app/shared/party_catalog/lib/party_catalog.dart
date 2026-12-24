import 'package:game_coup/coup.dart';
import 'package:game_coup/rules.dart' as coup_rules;
import 'package:game_hanabi/hanabi.dart';
import 'package:game_hanabi/rules.dart' as hanabi_rules;
import 'package:game_loveletter/loveletter.dart';
import 'package:game_loveletter/rules.dart' as loveletter_rules;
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
  'coup': GameInfo(
    id: 'coup',
    title: 'Coup',
    tagline: 'Bluffa i tuoi ruoli, sfida gli altri, resta l\'ultimo.',
    minPlayers: 2,
    maxPlayers: 6,
    accent: 0xFF4527A0,
    artAsset: 'assets/games/coup.png',
    rules: coup_rules.coupRules,
    create: (rng) => CoupGame(seats: [], rng: rng),
  ),
  'loveletter': GameInfo(
    id: 'loveletter',
    title: 'Love Letter',
    tagline: 'Sedici carte per consegnare la lettera alla principessa.',
    minPlayers: 2,
    maxPlayers: 4,
    accent: 0xFFB71C1C,
    artAsset: 'assets/games/loveletter.png',
    rules: loveletter_rules.loveLetterRules,
    create: (rng) => LoveLetterGame(seats: [], rng: rng),
  ),
  'hanabi': GameInfo(
    id: 'hanabi',
    title: 'Hanabi',
    tagline: 'Cooperativo: vedi le carte degli altri, non le tue.',
    minPlayers: 2,
    maxPlayers: 5,
    accent: 0xFF00838F,
    artAsset: 'assets/games/hanabi.png',
    rules: hanabi_rules.hanabiRules,
    create: (rng) => HanabiGame(seats: [], rng: rng),
  ),
};

/// The catalogue in display order.
List<GameInfo> get partyGames => partyCatalog.values.toList(growable: false);
