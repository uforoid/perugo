import 'package:flutter/material.dart';
import 'package:party_engine/party_engine.dart';

import '../games/illos.dart';
import '../games/kit.dart';

/// The illustrated tutorial: hero art, a one-line pitch, what the table looks
/// like, numbered steps with big glyphs, a couple of tips and one curiosity.
/// The full rules text is still there, folded away, for the stubborn.
class TutorialScreen extends StatelessWidget {
  const TutorialScreen({super.key, required this.info});

  final GameInfo info;

  @override
  Widget build(BuildContext context) {
    final accent = PartyStyle.accent(info);
    final t = info.tutorial;
    return Scaffold(
      backgroundColor: const Color(0xFF140C1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('Come si gioca'),
      ),
      body: PartyBackground(
        accent: accent,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _hero(context, accent, t),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (t != null) ...[
                    _chips(accent, t),
                    const SizedBox(height: 16),
                    GlassCard(
                      accent: accent,
                      highlight: true,
                      child: Text(
                        t.summary,
                        style: const TextStyle(
                            fontSize: 15, height: 1.35, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _illoCard(accent),
                  const SizedBox(height: 22),
                  if (t != null) ...[
                    _sectionTitle('Come si gioca', accent),
                    const SizedBox(height: 10),
                    for (var i = 0; i < t.steps.length; i++)
                      _StepCard(
                        index: i,
                        step: t.steps[i],
                        accent: accent,
                      ),
                    const SizedBox(height: 22),
                    if (t.tips.isNotEmpty) ...[
                      _sectionTitle('Consigli', accent),
                      const SizedBox(height: 10),
                      _tips(accent, t),
                      const SizedBox(height: 22),
                    ],
                    if (t.fact.isNotEmpty) _fact(accent, t),
                    const SizedBox(height: 22),
                  ],
                  _allRules(context, accent),
                  const SizedBox(height: 24),
                  PartyButton(
                    label: 'Ho capito, giochiamo',
                    icon: Icons.play_arrow_rounded,
                    accent: accent,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- hero ---

  Widget _hero(BuildContext context, Color accent, GameTutorial? t) {
    return SizedBox(
      height: 250,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            info.artAsset,
            fit: BoxFit.cover,
            frameBuilder: (_, child, frame, wasSync) => wasSync
                ? child
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: const Duration(milliseconds: 400),
                    child: child,
                  ),
            errorBuilder: (_, __, ___) => Center(
              child: Icon(Icons.casino, size: 90, color: accent.withValues(alpha: 0.7)),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF140C1E).withValues(alpha: 0.25),
                  const Color(0xFF140C1E).withValues(alpha: 0.92),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.title,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  info.tagline,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chips(Color accent, GameTutorial t) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _chip('👥 ${info.minPlayers}–${info.maxPlayers} giocatori', accent),
          _chip('⏱ ${t.duration}', accent),
          _chip('🎯 ${t.difficulty}', accent),
          _chip(t.cooperative ? '🤝 tutti insieme' : '⚔️ ognuno per sé', accent),
        ],
      );

  Widget _chip(String text, Color accent) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Text(text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget _sectionTitle(String text, Color accent) => Row(
        children: [
          Container(width: 4, height: 18, color: accent),
          const SizedBox(width: 8),
          Text(text,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w900)),
        ],
      );

  // --------------------------------------------------------------- board ---

  Widget _illoCard(Color accent) => GlassCard(
        accent: accent,
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        child: Column(
          children: [
            gameIllo(info.id, accent),
            const SizedBox(height: 10),
            const Text('Com\'è fatto il tavolo',
                style: TextStyle(fontSize: 11, color: Colors.white54)),
          ],
        ),
      );

  // ---------------------------------------------------------------- tips ---

  Widget _tips(Color accent, GameTutorial t) => SizedBox(
        height: 108,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: t.tips.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => Container(
            width: 250,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.32)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('💡 consiglio ${i + 1}',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: accent)),
                const SizedBox(height: 6),
                Expanded(
                  child: Text(t.tips[i],
                      style: const TextStyle(fontSize: 13, height: 1.3)),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _fact(Color accent, GameTutorial t) => GlassCard(
        accent: Colors.amber,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('🤯', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Lo sapevi?',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: Colors.amberAccent)),
                  const SizedBox(height: 4),
                  Text(t.fact, style: const TextStyle(fontSize: 13, height: 1.3)),
                ],
              ),
            ),
          ],
        ),
      );

  // ---------------------------------------------------------- full rules ---

  Widget _allRules(BuildContext context, Color accent) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          iconColor: accent,
          collapsedIconColor: Colors.white54,
          title: const Text('Regole complete',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          subtitle: const Text('Il testo per esteso, per i dubbi',
              style: TextStyle(fontSize: 11, color: Colors.white54)),
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: RulesContent(markdown: info.rules, accent: accent),
            ),
          ],
        ),
      );
}

/// One numbered step: big glyph, short title, one line of text. The cards slide
/// in one after the other so the eye follows the order.
class _StepCard extends StatefulWidget {
  const _StepCard({
    required this.index,
    required this.step,
    required this.accent,
  });

  final int index;
  final TutorialStep step;
  final Color accent;

  @override
  State<_StepCard> createState() => _StepCardState();
}

class _StepCardState extends State<_StepCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: 60 * widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = Curves.easeOut.transform(_c.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(24 * (1 - t), 0),
            child: child,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.6)),
                ),
                alignment: Alignment.center,
                child: Text(widget.step.emoji,
                    style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('${widget.index + 1}',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(widget.step.title,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(widget.step.text,
                        style: const TextStyle(
                            fontSize: 13, height: 1.32, color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
