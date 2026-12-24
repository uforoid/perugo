import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:party_engine/party_engine.dart';

/// Shared look & feel for the whole collection, so every game feels like part
/// of the same app while keeping its own accent colour.
class PartyStyle {
  static Color accent(GameInfo info) => Color(info.accent);

  static Color dark(Color c) =>
      Color.lerp(c, const Color(0xFF12081C), 0.55) ?? c;

  static Color light(Color c) =>
      Color.lerp(c, Colors.white, 0.35) ?? c;
}

/// Full-screen gradient background tinted with the game's accent colour.
class PartyBackground extends StatelessWidget {
  const PartyBackground({super.key, required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(accent, const Color(0xFF1A1024), 0.78) ?? accent,
            const Color(0xFF140C1E),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Frosted panel used for every block of information.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accent,
    this.highlight = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? accent;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final a = accent ?? Theme.of(context).colorScheme.primary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: highlight ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: a.withValues(alpha: highlight ? 0.85 : 0.25),
          width: highlight ? 1.6 : 1,
        ),
      ),
      child: child,
    );
  }
}

/// Big friendly button; [tone] picks the visual weight.
class PartyButton extends StatelessWidget {
  const PartyButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.tone = PartyButtonTone.primary,
    this.accent,
    this.expand = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final PartyButtonTone tone;
  final Color? accent;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final a = accent ?? Theme.of(context).colorScheme.primary;
    final enabled = onPressed != null;

    Color fg() {
      if (!enabled) return Colors.white38;
      switch (tone) {
        case PartyButtonTone.primary:
          return Colors.white;
        case PartyButtonTone.ghost:
          return Colors.white70;
      }
    }

    final Widget content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: fg()),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: fg(),
            ),
          ),
        ),
      ],
    );

    final bg = switch (tone) {
      PartyButtonTone.primary => enabled ? a : Colors.white12,
      PartyButtonTone.ghost => Colors.white.withValues(alpha: 0.06),
    };

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled ? 1 : 0.75,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            child: content,
          ),
        ),
      ),
    );
  }
}

enum PartyButtonTone { primary, ghost }

/// Small pill with a player name, highlightable when it is their turn.
class SeatPill extends StatelessWidget {
  const SeatPill({
    super.key,
    required this.name,
    this.accent,
    this.highlight = false,
    this.dim = false,
    this.trailing,
    this.leading,
  });

  final String name;
  final Color? accent;
  final bool highlight;
  final bool dim;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final a = accent ?? Theme.of(context).colorScheme.primary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? a.withValues(alpha: 0.28)
            : Colors.white.withValues(alpha: dim ? 0.03 : 0.08),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: highlight ? a : Colors.white.withValues(alpha: 0.12),
        ),
        boxShadow: highlight
            ? [BoxShadow(color: a.withValues(alpha: 0.45), blurRadius: 14)]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          Opacity(
            opacity: dim ? 0.5 : 1,
            child: Text(name,
                style: TextStyle(
                  fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                  color: Colors.white,
                )),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// "Tocca a te" / "Tocca a Giulia" banner with a soft pulse.
class TurnBanner extends StatefulWidget {
  const TurnBanner({
    super.key,
    required this.text,
    required this.accent,
    this.mine = false,
  });

  final String text;
  final Color accent;
  final bool mine;

  @override
  State<TurnBanner> createState() => _TurnBannerState();
}

class _TurnBannerState extends State<TurnBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = Curves.easeInOut.transform(_c.value);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: widget.accent.withValues(alpha: 0.18 + 0.14 * t),
            border: Border.all(
              color: widget.accent.withValues(alpha: 0.6 + 0.35 * t),
            ),
            boxShadow: [
              BoxShadow(
                color: widget.accent.withValues(alpha: 0.18 + 0.22 * t),
                blurRadius: 18 + 10 * t,
              )
            ],
          ),
          child: Text(
            widget.text,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: Colors.white,
              fontSize: widget.mine ? 16 : 14,
            ),
          ),
        );
      },
    );
  }
}

/// Short shake used to nudge the player when the server refuses a move.
class ShakeWidget extends StatefulWidget {
  const ShakeWidget({super.key, required this.trigger, required this.child});

  /// Change this value to trigger a shake.
  final int trigger;
  final Widget child;

  @override
  State<ShakeWidget> createState() => _ShakeWidgetState();
}

class _ShakeWidgetState extends State<ShakeWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  @override
  void didUpdateWidget(covariant ShakeWidget old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(math.sin(_c.value * math.pi * 6) * 7 * (1 - _c.value), 0),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Reveals a card/wall with a quick flip-in animation.
class FlipIn extends StatefulWidget {
  const FlipIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.axis = Axis.horizontal,
  });

  final Widget child;
  final Duration delay;
  final Axis axis;

  @override
  State<FlipIn> createState() => _FlipInState();
}

class _FlipInState extends State<FlipIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  bool _started = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted && !_started) {
        _started = true;
        _c.forward();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final v = Curves.easeOutBack.transform(_c.value.clamp(0.0, 1.0));
        final angle = (1 - _c.value) * math.pi;
        return Opacity(
          opacity: _c.value.clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(widget.axis == Axis.horizontal ? angle : 0)
              ..rotateX(widget.axis == Axis.vertical ? angle : 0)
              ..scale(0.86 + 0.14 * v),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Celebration burst for the end of a match.
class WinBurst extends StatefulWidget {
  const WinBurst({super.key, required this.color, this.size = 120});

  final Color color;
  final double size;

  @override
  State<WinBurst> createState() => _WinBurstState();
}

class _WinBurstState extends State<WinBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _BurstPainter(_c.value, widget.color)),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final p = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 14; i++) {
      final base = i / 14 * math.pi * 2;
      final phase = (t + i * 0.13) % 1.0;
      final dist = size.width * 0.12 + phase * size.width * 0.38;
      final pos = c + Offset(math.cos(base), math.sin(base)) * dist;
      p.color = color.withValues(alpha: (1 - phase) * 0.9);
      canvas.drawCircle(pos, 3.6 * (1 - phase) + 1.2, p);
    }
    canvas.drawCircle(
      c,
      size.width * 0.16,
      Paint()..color = color.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}

/// Renders the small markdown subset used by the rules texts:
/// `# `, `## `, `- `, `1. ` and `**bold**`.
class RulesContent extends StatelessWidget {
  const RulesContent({super.key, required this.markdown, this.accent});

  final String markdown;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final a = accent ?? Theme.of(context).colorScheme.primary;
    final blocks = <Widget>[];
    for (final raw in markdown.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        blocks.add(const SizedBox(height: 10));
        continue;
      }
      if (line.startsWith('# ')) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(line.substring(2),
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
        ));
      } else if (line.startsWith('## ')) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 4),
          child: Text(line.substring(3),
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 17, color: a)),
        ));
      } else if (line.startsWith('- ')) {
        blocks.add(_bullet(context, line.substring(2), a, '•'));
      } else if (RegExp(r'^\d+\. ').hasMatch(line)) {
        final n = line.substring(0, line.indexOf('.'));
        blocks.add(_bullet(context, line.substring(line.indexOf('.') + 2), a, n));
      } else {
        blocks.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: _rich(context, line),
        ));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: blocks);
  }

  Widget _bullet(BuildContext context, String text, Color a, String marker) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Text(marker,
                style: TextStyle(fontWeight: FontWeight.w800, color: a)),
          ),
          Expanded(child: _rich(context, text)),
        ],
      ),
    );
  }

  Widget _rich(BuildContext context, String text) {
    final spans = <InlineSpan>[];
    var bold = false;
    for (final part in text.split('**')) {
      spans.add(TextSpan(
        text: part,
        style: TextStyle(
          fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
          height: 1.35,
        ),
      ));
      bold = !bold;
    }
    return RichText(
      text: TextSpan(
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: Colors.white.withValues(alpha: 0.88)),
        children: spans,
      ),
    );
  }
}
