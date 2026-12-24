/// Contract shared by every party game: one lobby, one seat model, one way to
/// receive intents and one way to render a redacted view. The LAN host and the
/// online room server only ever talk to this interface, so adding a game means
/// adding a rules package — no networking code.
library party_engine;

export 'src/game_info.dart';
export 'src/game_tutorial.dart';
export 'src/party_game.dart';
export 'src/party_seat.dart';
