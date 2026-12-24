import 'package:game_avalon/avalon.dart';
import 'package:game_avalon/tutorial.dart' as avalon_tut;
import 'package:game_avalon/rules.dart' as avalon_rules;
import 'package:game_codenames/codenames.dart';
import 'package:game_codenames/tutorial.dart' as codenames_tut;
import 'package:game_codenames/rules.dart' as codenames_rules;
import 'package:game_coup/coup.dart';
import 'package:game_coup/tutorial.dart' as coup_tut;
import 'package:game_coup/rules.dart' as coup_rules;
import 'package:game_dixit/dixit.dart';
import 'package:game_dixit/rules.dart' as dixit_rules;
import 'package:game_dixit/tutorial.dart' as dixit_tut;
import 'package:game_hanabi/hanabi.dart';
import 'package:game_hanabi/tutorial.dart' as hanabi_tut;
import 'package:game_hanabi/rules.dart' as hanabi_rules;
import 'package:game_loveletter/loveletter.dart';
import 'package:game_loveletter/tutorial.dart' as loveletter_tut;
import 'package:game_loveletter/rules.dart' as loveletter_rules;
import 'package:game_onuw/onuw.dart';
import 'package:game_onuw/tutorial.dart' as onuw_tut;
import 'package:game_onuw/rules.dart' as onuw_rules;
import 'package:game_skull/rules.dart';
import 'package:game_skull/tutorial.dart' as skull_tut;
import 'package:game_skull/skull.dart';
import 'package:game_secret_hitler/rules.dart' as secret_hitler_rules;
import 'package:game_secret_hitler/tutorial.dart' as secret_hitler_tut;
import 'package:game_secret_hitler/secret_hitler.dart';
import 'package:game_spyfall/rules.dart' as spyfall_rules;
import 'package:game_spyfall/tutorial.dart' as spyfall_tut;
import 'package:game_spyfall/spyfall.dart';
import 'package:game_wavelength/rules.dart' as wavelength_rules;
import 'package:game_wavelength/tutorial.dart' as wavelength_tut;
import 'package:game_wavelength/wavelength.dart';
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
    tutorial: skull_tut.skullTutorial,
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
    tutorial: coup_tut.coupTutorial,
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
    tutorial: loveletter_tut.loveLetterTutorial,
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
    tutorial: hanabi_tut.hanabiTutorial,
    create: (rng) => HanabiGame(seats: [], rng: rng),
  ),
  'spyfall': GameInfo(
    id: 'spyfall',
    title: 'Spyfall',
    tagline: 'Tutti sanno dove sono… tranne la spia.',
    minPlayers: 4,
    maxPlayers: 8,
    accent: 0xFF00695C,
    artAsset: 'assets/games/spyfall.png',
    rules: spyfall_rules.spyfallRules,
    tutorial: spyfall_tut.spyfallTutorial,
    create: (rng) => SpyfallGame(seats: [], rng: rng),
  ),
  'onuw': GameInfo(
    id: 'onuw',
    title: 'One Night Ultimate Werewolf',
    tagline: 'Una sola notte, un solo voto: scopri chi è il lupo.',
    minPlayers: 3,
    maxPlayers: 10,
    accent: 0xFF283593,
    artAsset: 'assets/games/onuw.png',
    rules: onuw_rules.onuwRules,
    tutorial: onuw_tut.onuwTutorial,
    create: (rng) => OnuwGame(seats: [], rng: rng),
  ),
  'avalon': GameInfo(
    id: 'avalon',
    title: 'Avalon',
    tagline: 'Servi Artù o Mordred: missioni, voti e un traditore da smascherare.',
    minPlayers: 5,
    maxPlayers: 10,
    accent: 0xFF2E7D32,
    artAsset: 'assets/games/avalon.png',
    rules: avalon_rules.avalonRules,
    tutorial: avalon_tut.avalonTutorial,
    create: (rng) => AvalonGame(seats: [], rng: rng),
  ),
  'secret_hitler': GameInfo(
    id: 'secret_hitler',
    title: 'Secret Hitler',
    tagline: 'Due fazioni, cinque leggi liberali, un cancelliere da non eleggere.',
    minPlayers: 5,
    maxPlayers: 10,
    accent: 0xFF37474F,
    artAsset: 'assets/games/secret_hitler.png',
    rules: secret_hitler_rules.secretHitlerRules,
    tutorial: secret_hitler_tut.secretHitlerTutorial,
    create: (rng) => SecretHitlerGame(seats: [], rng: rng),
  ),
  'wavelength': GameInfo(
    id: 'wavelength',
    title: 'Wavelength',
    tagline: 'Un indizio, una manopola, una squadra che deve leggerti nel pensiero.',
    minPlayers: 3,
    maxPlayers: 8,
    accent: 0xFF7B1FA2,
    artAsset: 'assets/games/wavelength.png',
    rules: wavelength_rules.wavelengthRules,
    tutorial: wavelength_tut.wavelengthTutorial,
    create: (rng) => WavelengthGame(seats: [], rng: rng),
  ),
  'codenames': GameInfo(
    id: 'codenames',
    title: 'Codenames',
    tagline: 'Una parola, un numero: la tua squadra deve capire quali.',
    minPlayers: 4,
    maxPlayers: 8,
    accent: 0xFF1565C0,
    artAsset: 'assets/games/codenames.png',
    rules: codenames_rules.codenamesRules,
    tutorial: codenames_tut.codenamesTutorial,
    create: (rng) => CodenamesGame(seats: [], rng: rng),
  ),
  'dixit': GameInfo(
    id: 'dixit',
    title: 'Dixit',
    tagline: 'Una frase e tante carte: indovina quella del narratore.',
    minPlayers: 3,
    maxPlayers: 6,
    accent: 0xFF3F51B5,
    artAsset: 'assets/games/dixit.png',
    rules: dixit_rules.dixitRules,
    tutorial: dixit_tut.dixitTutorial,
    create: (rng) => DixitGame(seats: [], rng: rng),
  ),
};

/// The catalogue in display order.
List<GameInfo> get partyGames => partyCatalog.values.toList(growable: false);
