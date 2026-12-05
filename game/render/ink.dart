import 'dart:ui';

/// Shared paints plus the per-sprite tint (fade + hit flash) applied to every
/// colour, so whole characters fade or flash without `saveLayer`.
class Ink {
  final Paint fill = Paint();
  final Paint line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

  /// 0..1 opacity of the sprite being drawn.
  double alpha = 1;

  /// 0..1 hit flash toward [flashColor].
  double flash = 0;
  Color flashColor = const Color(0xFFF2EEE4);

  void reset({double alpha = 1, double flash = 0}) {
    this.alpha = alpha;
    this.flash = flash;
  }

  Color tint(Color c, [double a = 1]) {
    final base = flash > 0 ? Color.lerp(c, flashColor, flash * 0.75)! : c;
    return base.withValues(alpha: (c.a * a * alpha).clamp(0.0, 1.0));
  }

  Paint f(Color c, [double a = 1]) => fill..color = tint(c, a);

  Paint s(Color c, double width, [double a = 1]) => line
    ..color = tint(c, a)
    ..strokeWidth = width;

  Paint g(Color c, [double a = 1]) => glow..color = tint(c, a);
}

/// Darker / lighter variants used for simple volume shading.
Color shade(Color c, [double amount = 0.35]) => Color.lerp(c, const Color(0xFF000000), amount)!;
Color light(Color c, [double amount = 0.25]) => Color.lerp(c, const Color(0xFFFFFFFF), amount)!;
