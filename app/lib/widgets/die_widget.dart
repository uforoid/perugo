import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A Perudo die. Face 1 is Paco (the wild ace) and is drawn as a star.
class DieWidget extends StatelessWidget {
  const DieWidget({
    super.key,
    required this.value,
    this.size = 56,
    this.hidden = false,
    this.dim = false,
  });

  final int value;
  final double size;
  final bool hidden;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = hidden
        ? scheme.surfaceContainerHighest
        : (value == 1 ? const Color(0xFF2E7D32) : Colors.white);
    final pip = hidden
        ? Colors.white24
        : (value == 1 ? Colors.white : const Color(0xFF1B1B1B));
    return Opacity(
      opacity: dim ? 0.35 : 1,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(size * 0.18),
          border: Border.all(
            color: hidden ? Colors.white24 : scheme.outlineVariant,
            width: 1,
          ),
          boxShadow: hidden
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  )
                ],
        ),
        child: hidden
            ? Center(
                child: Icon(Icons.help_outline,
                    size: size * 0.45, color: Colors.white24),
              )
            : CustomPaint(painter: _PipPainter(value: value, color: pip)),
      ),
    );
  }
}

class _PipPainter extends CustomPainter {
  _PipPainter({required this.value, required this.color});
  final int value;
  final Color color;

  static const _layouts = <int, List<Offset>>{
    2: [Offset(0.28, 0.28), Offset(0.72, 0.72)],
    3: [Offset(0.26, 0.26), Offset(0.5, 0.5), Offset(0.74, 0.74)],
    4: [
      Offset(0.28, 0.28),
      Offset(0.72, 0.28),
      Offset(0.28, 0.72),
      Offset(0.72, 0.72)
    ],
    5: [
      Offset(0.26, 0.26),
      Offset(0.74, 0.26),
      Offset(0.5, 0.5),
      Offset(0.26, 0.74),
      Offset(0.74, 0.74)
    ],
    6: [
      Offset(0.28, 0.24),
      Offset(0.72, 0.24),
      Offset(0.28, 0.5),
      Offset(0.72, 0.5),
      Offset(0.28, 0.76),
      Offset(0.72, 0.76)
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (value == 1) {
      _paintStar(canvas, size, paint);
      return;
    }
    final pts = _layouts[value] ?? const <Offset>[];
    final r = size.width * 0.085;
    for (final p in pts) {
      canvas.drawCircle(
          Offset(p.dx * size.width, p.dy * size.height), r, paint);
    }
  }

  void _paintStar(Canvas canvas, Size size, Paint paint) {
    final c = Offset(size.width / 2, size.height / 2);
    final rOuter = size.width * 0.32;
    final rInner = rOuter * 0.45;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? rOuter : rInner;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_PipPainter old) =>
      old.value != value || old.color != color;
}
