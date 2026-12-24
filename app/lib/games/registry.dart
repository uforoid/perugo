import 'package:flutter/material.dart';

import 'avalon_view.dart';
import 'codenames_view.dart';
import 'coup_view.dart';
import 'dixit_view.dart';
import 'game_ctx.dart';
import 'hanabi_view.dart';
import 'loveletter_view.dart';
import 'onuw_view.dart';
import 'secret_hitler_view.dart';
import 'skull_view.dart';
import 'spyfall_view.dart';
import 'wavelength_view.dart';

/// Maps a game id to the widget that draws it.
///
/// Adding a game: write the rules package, add it to `party_catalog`, write a
/// `<game>_view.dart` with a widget taking a [GameCtx], and register it here.
typedef GameViewBuilder = Widget Function(GameCtx ctx);

final Map<String, GameViewBuilder> gameViews = {
  'skull': (ctx) => SkullView(c: ctx),
  'coup': (ctx) => CoupView(c: ctx),
  'loveletter': (ctx) => LoveLetterView(c: ctx),
  'hanabi': (ctx) => HanabiView(c: ctx),
  'spyfall': (ctx) => SpyfallView(c: ctx),
  'onuw': (ctx) => OnuwView(c: ctx),
  'avalon': (ctx) => AvalonView(c: ctx),
  'secret_hitler': (ctx) => SecretHitlerView(c: ctx),
  'wavelength': (ctx) => WavelengthView(c: ctx),
  'codenames': (ctx) => CodenamesView(c: ctx),
  'dixit': (ctx) => DixitView(c: ctx),
};

Widget buildGameView(GameCtx ctx) {
  final builder = gameViews[ctx.info.id];
  if (builder != null) return builder(ctx);
  return _MissingView(title: ctx.info.title);
}

class _MissingView extends StatelessWidget {
  const _MissingView({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('$title non è ancora disponibile in questa versione',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70)),
    );
  }
}
