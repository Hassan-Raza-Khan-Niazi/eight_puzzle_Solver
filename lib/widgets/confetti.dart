import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Confetti burst that plays whenever [trigger] changes.
class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({super.key, required this.trigger});
  final int trigger;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  static const _seconds = 2.5;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_seconds * 1000).round()),
  );
  final _rng = Random();
  List<_Particle> _particles = [];

  @override
  void didUpdateWidget(ConfettiOverlay old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger > 0) {
      _particles = List.generate(90, (_) => _Particle.random(_rng));
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder:
            (context, _) => CustomPaint(
              size: Size.infinite,
              painter: _ConfettiPainter(
                _particles,
                _c.value * _seconds,
                _c.isAnimating ? 1 - _c.value : 0,
              ),
            ),
      ),
    );
  }
}

class _Particle {
  _Particle(this.vx, this.vy, this.spin, this.size, this.color);
  final double vx, vy, spin, size;
  final Color color;

  factory _Particle.random(Random r) => _Particle(
    (r.nextDouble() - 0.5) * 1.2, // screen widths / sec
    -0.5 - r.nextDouble() * 0.8, // screen heights / sec (upward)
    (r.nextDouble() - 0.5) * 12,
    6 + r.nextDouble() * 6,
    AppColors.confetti[r.nextInt(AppColors.confetti.length)],
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.t, this.opacity);
  final List<_Particle> particles;
  final double t;
  final double opacity;
  static const _gravity = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final paint = Paint();
    for (final p in particles) {
      final x = size.width * (0.5 + p.vx * t);
      final y = size.height * (0.4 + p.vy * t + 0.5 * _gravity * t * t);
      paint.color = p.color.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: p.size,
          height: p.size * 0.5,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => true;
}
