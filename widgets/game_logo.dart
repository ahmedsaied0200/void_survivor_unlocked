import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/palette.dart';

/// Stencil-style "VOID SURVIVOR" logo: worn off-white lettering with a
/// blood-red bar and a faint flicker, like paint on a ruined wall.
class GameLogo extends StatefulWidget {
  const GameLogo({super.key, this.size = 46, this.centered = false});
  final double size;

  /// Centre both lines (splash) instead of left-aligning them (menu).
  final bool centered;

  @override
  State<GameLogo> createState() => _GameLogoState();
}

class _GameLogoState extends State<GameLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        // A brief failing-light flicker once per cycle.
        final flicker = (t > 0.81 && t < 0.83) || (t > 0.86 && t < 0.865) ? 0.45 : 1.0;
        return Opacity(
          opacity: flicker,
          child: Column(
            crossAxisAlignment: widget.centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'VOID',
                style: TextStyle(
                  fontSize: s,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  letterSpacing: s * 0.22,
                  color: Palette.white,
                  shadows: const [Shadow(color: Color(0xCC000000), offset: Offset(3, 3), blurRadius: 2)],
                ),
              ),
              SizedBox(height: s * 0.1),
              CustomPaint(
                painter: _BloodBarPainter(t),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: s * 0.12, vertical: s * 0.06),
                  child: Text(
                    'SURVIVOR',
                    style: TextStyle(
                      fontSize: s * 0.42,
                      fontWeight: FontWeight.w900,
                      letterSpacing: s * 0.3,
                      color: const Color(0xFF15100E),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Rough red painted strip with drips behind "SURVIVOR".
class _BloodBarPainter extends CustomPainter {
  _BloodBarPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Palette.blood;
    final rnd = math.Random(3);
    final path = Path()..moveTo(0, 2);
    // Ragged top and bottom edges.
    for (double x = 0; x <= size.width; x += 6) {
      path.lineTo(x, rnd.nextDouble() * 3);
    }
    for (double x = size.width; x >= 0; x -= 6) {
      path.lineTo(x, size.height - rnd.nextDouble() * 3);
    }
    path.close();
    canvas.drawPath(path, p);
    // Drips slowly extending.
    for (var i = 0; i < 5; i++) {
      final x = size.width * (0.1 + 0.19 * i) + rnd.nextDouble() * 8;
      final len = 4 + rnd.nextDouble() * 10 + 4 * math.sin(t * math.pi * 2 + i).abs();
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - 2, 3, len), const Radius.circular(1.5)), p);
    }
    // Worn texture specks.
    final worn = Paint()..color = const Color(0x55000000);
    for (var i = 0; i < 40; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height), rnd.nextDouble() * 1.4, worn);
    }
  }

  @override
  bool shouldRepaint(covariant _BloodBarPainter old) => old.t != t;
}
