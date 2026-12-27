import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// One-shot confetti burst. Deterministic (seeded) so it is test-friendly and
/// light: no controllers, just a 0..1 tween drawn by a painter.
class ConfettiBurst extends StatelessWidget {
  const ConfettiBurst({super.key, this.height = 140, this.seed = 7});
  final double height;
  final int seed;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1800),
      curve: Curves.easeOutCubic,
      builder: (_, t, _) => CustomPaint(
        size: Size(double.infinity, height),
        painter: _ConfettiPainter(t, seed),
      ),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.seed);
  final double t;
  final int seed;

  static const _colors = [
    AppColors.primary,
    AppColors.accent,
    AppColors.gold,
    AppColors.warning,
    AppColors.danger,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final origin = Offset(size.width / 2, size.height * 0.55);
    for (var i = 0; i < 46; i++) {
      final angle = -math.pi * (0.1 + 0.8 * rnd.nextDouble());
      final speed = 0.5 + rnd.nextDouble();
      final spin = rnd.nextDouble() * math.pi * 2;
      final dist = size.height * 1.1 * speed * t;
      final gravity = size.height * 0.55 * t * t;
      final p =
          origin +
          Offset(
            math.cos(angle) * dist * 1.3,
            math.sin(angle) * dist + gravity,
          );
      final paint = Paint()
        ..color = _colors[i % _colors.length].withValues(
          alpha: (1 - t * t).clamp(0, 1),
        );
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(spin + t * 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -2, 8, 4),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
