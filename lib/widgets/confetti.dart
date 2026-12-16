import 'dart:math';

import 'package:flutter/material.dart';

/// A single burst of falling confetti over [child]. Skipped when the phone is
/// set to reduce motion.
class Confetti extends StatefulWidget {
  final Widget child;

  const Confetti({super.key, required this.child});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(vsync: this, duration: const Duration(seconds: 3));
  final _pieces = List.generate(70, (_) => _Piece(Random()));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || MediaQuery.disableAnimationsOf(context)) return;
    _started = true;
    _animation.forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      foregroundPainter: _ConfettiPainter(_animation, _pieces, [
        colors.primary,
        colors.tertiary,
        colors.primaryContainer,
        Colors.amber,
        Colors.teal,
      ]),
      child: widget.child,
    );
  }
}

class _Piece {
  final double x, delay, speed, sway, spin, size;
  final int color;

  _Piece(Random r)
    : x = r.nextDouble(),
      delay = r.nextDouble() * 0.35,
      speed = 0.9 + r.nextDouble() * 0.7,
      sway = r.nextDouble() * 2 * pi,
      spin = 4 + r.nextDouble() * 10,
      size = 6 + r.nextDouble() * 6,
      color = r.nextInt(5);
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> animation;
  final List<_Piece> pieces;
  final List<Color> colors;

  _ConfettiPainter(this.animation, this.pieces, this.colors) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    if (!animation.isAnimating) return;
    final paint = Paint();
    final fade = ((1 - animation.value) * 4).clamp(0.0, 1.0);
    canvas.clipRect(Offset.zero & size);
    for (final p in pieces) {
      final t = (animation.value - p.delay) / (1 - p.delay);
      if (t <= 0) continue;
      paint.color = colors[p.color].withValues(alpha: fade);
      canvas
        ..save()
        ..translate(p.x * size.width + sin(p.sway + t * 6) * 18, t * p.speed * size.height - 12)
        ..rotate(p.sway + t * p.spin)
        ..drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => true;
}
