import 'dart:math' as math;
import 'dart:ui';

final Paint _flame = Paint();

/// Small flames licking a burning body. The canvas origin must be at the
/// body centre; [seed] keeps each enemy's flicker out of step.
void paintBurnFlames(Canvas canvas, double radius, double time, double seed) {
  for (var i = 0; i < 4; i++) {
    final a = seed + i * 1.7 + time * 3;
    final f = 0.5 + 0.5 * math.sin(time * 11 + i * 2.1 + seed);
    _flame.color = Color.lerp(const Color(0xFFE0582A), const Color(0xFFF2C24A), f)!.withValues(alpha: 0.75);
    canvas.drawCircle(
      Offset(math.cos(a) * radius * 0.55, math.sin(a) * radius * 0.55 - f * 3),
      radius * (0.22 + 0.16 * f),
      _flame,
    );
  }
}
