import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Gritty menu backdrop: smoky dusk sky, ruined city skyline, drifting fog,
/// falling ash and a slow red emergency light.
class VoidBackground extends StatefulWidget {
  const VoidBackground({super.key, this.child});
  final Widget? child;

  @override
  State<VoidBackground> createState() => _VoidBackgroundState();
}

class _VoidBackgroundState extends State<VoidBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  final List<_Ash> _ash = List.generate(80, (i) => _Ash(math.Random(i)));
  final _Skyline _skyline = _Skyline(math.Random(7));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: _BackgroundPainter(_c, _ash, _skyline))),
        ?widget.child,
      ],
    );
  }
}

class _Ash {
  _Ash(math.Random r)
      : x = r.nextDouble(),
        y = r.nextDouble(),
        speed = 0.008 + r.nextDouble() * 0.02,
        size = 0.6 + r.nextDouble() * 1.6,
        phase = r.nextDouble() * math.pi * 2,
        ember = r.nextDouble() < 0.12;
  final double x, y, speed, size, phase;
  final bool ember;
}

/// Pre-generated building silhouettes (relative units, 0..1 width).
class _Skyline {
  _Skyline(math.Random r) {
    var x = 0.0;
    while (x < 1.0) {
      final w = 0.03 + r.nextDouble() * 0.07;
      final h = 0.12 + r.nextDouble() * 0.3;
      final broken = r.nextDouble() < 0.4;
      final windows = <Offset>[];
      for (var i = 0; i < 4; i++) {
        if (r.nextDouble() < 0.35) windows.add(Offset(r.nextDouble(), r.nextDouble()));
      }
      far.add((x, w, h * 0.7, broken));
      near.add((x + w * 0.4, w * 1.1, h, broken, windows));
      x += w * (0.7 + r.nextDouble() * 0.5);
    }
  }

  final List<(double, double, double, bool)> far = [];
  final List<(double, double, double, bool, List<Offset>)> near = [];
}

class _BackgroundPainter extends CustomPainter {
  _BackgroundPainter(this.anim, this.ash, this.skyline) : super(repaint: anim);

  final Animation<double> anim;
  final List<_Ash> ash;
  final _Skyline skyline;
  final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value * 30; // seconds
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;

    // Smoky dusk sky.
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF0C0D0E), Color(0xFF1E1A17), Color(0xFF2E231C), Color(0xFF121212)],
      stops: [0, 0.45, 0.68, 1],
    ).createShader(rect);
    canvas.drawRect(rect, _p);
    _p.shader = null;

    // Distant fire glow on the horizon.
    final flicker = 0.85 + 0.15 * math.sin(t * 3.1) * math.sin(t * 1.7);
    _p.shader = RadialGradient(colors: [
      const Color(0xFF8A3A16).withValues(alpha: 0.35 * flicker),
      const Color(0x00000000),
    ]).createShader(Rect.fromCircle(center: Offset(w * 0.72, h * 0.72), radius: w * 0.45));
    canvas.drawRect(rect, _p);
    _p.shader = null;

    // Skyline silhouettes (far = lighter haze, near = black).
    final ground = h * 0.78;
    _p.color = const Color(0xFF221D1A);
    for (final b in skyline.far) {
      final bx = b.$1 * w, bw = b.$2 * w, bh = b.$3 * h;
      final path = Path()
        ..moveTo(bx, ground)
        ..lineTo(bx, ground - bh)
        ..lineTo(bx + bw * (b.$4 ? 0.6 : 1), ground - bh * (b.$4 ? 0.8 : 1))
        ..lineTo(bx + bw, ground - bh * (b.$4 ? 0.55 : 1))
        ..lineTo(bx + bw, ground)
        ..close();
      canvas.drawPath(path, _p);
    }
    for (final b in skyline.near) {
      final bx = b.$1 * w, bw = b.$2 * w, bh = b.$3 * h;
      _p.color = const Color(0xFF0D0D0D);
      final path = Path()
        ..moveTo(bx, h)
        ..lineTo(bx, ground - bh)
        ..lineTo(bx + bw * 0.4, ground - bh)
        ..lineTo(bx + bw * (b.$4 ? 0.55 : 0.4), ground - bh * (b.$4 ? 0.7 : 1))
        ..lineTo(bx + bw, ground - bh * (b.$4 ? 0.82 : 1))
        ..lineTo(bx + bw, h)
        ..close();
      canvas.drawPath(path, _p);
      // A few dim, flickering lit windows.
      for (final win in b.$5) {
        final on = math.sin(t * 0.7 + win.dx * 20) > -0.3;
        if (!on) continue;
        _p.color = const Color(0xFF6E5A3A).withValues(alpha: 0.5);
        canvas.drawRect(Rect.fromLTWH(bx + bw * (0.15 + win.dx * 0.6), ground - bh * (0.2 + win.dy * 0.6), 3, 4), _p);
      }
    }
    // Rubble ground band.
    _p.color = const Color(0xFF0A0A0A);
    canvas.drawRect(Rect.fromLTWH(0, ground, w, h - ground), _p);

    // Slow fog banks.
    for (var i = 0; i < 4; i++) {
      final fx = ((t * (0.006 + i * 0.003) + i * 0.27) % 1.4 - 0.2) * w;
      final fy = h * (0.55 + i * 0.09);
      _p.shader = RadialGradient(colors: [
        const Color(0xFF5A544C).withValues(alpha: 0.10),
        const Color(0x00000000),
      ]).createShader(Rect.fromCircle(center: Offset(fx, fy), radius: w * 0.35));
      canvas.drawRect(rect, _p);
    }
    _p.shader = null;

    // Falling ash and the odd ember.
    for (final a in ash) {
      final y = (a.y + t * a.speed) % 1.0;
      final x = (a.x + math.sin(t * 0.4 + a.phase) * 0.015 + t * 0.002) % 1.0;
      final c = a.ember
          ? Color.lerp(const Color(0xFFC0622A), const Color(0xFF7A3A1A), 0.5 + 0.5 * math.sin(t * 4 + a.phase))!
          : const Color(0xFF9A948A);
      _p.color = c.withValues(alpha: a.ember ? 0.8 : 0.35);
      canvas.drawCircle(Offset(x * w, y * h), a.size, _p);
    }

    // Slow rotating red emergency light from the top-left.
    final beam = (math.sin(t * 0.8) + 1) / 2;
    _p.shader = RadialGradient(colors: [
      const Color(0xFF8E1A14).withValues(alpha: 0.10 + 0.12 * beam),
      const Color(0x00000000),
    ]).createShader(Rect.fromCircle(center: Offset(w * 0.08, -h * 0.1), radius: h * 0.9));
    canvas.drawRect(rect, _p);
    _p.shader = null;

    // Heavy vignette.
    _p.shader = RadialGradient(
      colors: const [Color(0x00000000), Color(0xC0000000)],
      stops: const [0.55, 1],
    ).createShader(Rect.fromCircle(center: Offset(w / 2, h / 2), radius: math.max(w, h) * 0.75));
    canvas.drawRect(rect, _p);
    _p.shader = null;
  }

  @override
  bool shouldRepaint(covariant _BackgroundPainter oldDelegate) => false;
}
