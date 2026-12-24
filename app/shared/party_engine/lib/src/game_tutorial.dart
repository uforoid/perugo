/// One illustrated step of a tutorial.
class TutorialStep {
  const TutorialStep({
    required this.emoji,
    required this.title,
    required this.text,
  });

  /// Big glyph shown on the card (an emoji keeps it colourful and needs no art).
  final String emoji;

  /// Two or three words.
  final String title;

  /// One short line: a tutorial you have to read in full is a manual.
  final String text;
}

/// The short, visual version of the rules. The long [GameInfo.rules] text stays
/// available as "regole complete", but this is what a new player reads.
class GameTutorial {
  const GameTutorial({
    required this.summary,
    required this.steps,
    required this.tips,
    required this.fact,
    required this.duration,
    required this.difficulty,
    this.cooperative = false,
  });

  /// One sentence: what the game is about.
  final String summary;

  final List<TutorialStep> steps;

  /// Two or three short advice lines.
  final List<String> tips;

  /// "Lo sapevi?" — one curiosity, to end the tutorial with a smile.
  final String fact;

  /// e.g. '10–20 min'
  final String duration;

  /// 'Facile' | 'Media' | 'Impegnativa'
  final String difficulty;

  final bool cooperative;
}
