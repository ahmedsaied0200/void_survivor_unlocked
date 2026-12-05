import 'dart:math' as math;
import 'dart:ui';

/// The VOID SURVIVOR emblem: a cracked skull inside a blood-red crosshair.
///
/// Used by the in-app splash screen and by `tool/generate_branding_test.dart`
/// to render the app icons and native splash images, so all branding stays
/// identical.
class EmblemPainter {
  const EmblemPainter._();

  static const Color background = Color(0xFF141210);
  static const Color bone = Color(0xFFD9CFBA);
  static const Color boneShade = Color(0xFFA89E88);
  static const Color socket = Color(0xFF1A1210);
  static const Color blood = Color(0xFFA8231D);
  static const Color bloodDark = Color(0xFF5E120E);

  /// Gritty square background (concrete, splatter, vignette) for full-bleed
  /// icons. [size] is the side length.
  static void paintBackground(Canvas c, double size) {
    final rect = Rect.fromLTWH(0, 0, size, size);
    c.drawRect(
      rect,
      Paint()
        ..shader = Gradient.radial(
          Offset(size * 0.45, size * 0.4),
          size * 0.75,
          [const Color(0xFF3B3732), const Color(0xFF221F1C), background],
          [0, 0.55, 1],
        ),
    );
    final rnd = math.Random(11);
    final speck = Paint();
    for (var i = 0; i < (size * size / 90).clamp(200, 6000); i++) {
      speck.color = rnd.nextBool() ? const Color(0x18000000) : const Color(0x0EFFFFFF);
      c.drawCircle(Offset(rnd.nextDouble() * size, rnd.nextDouble() * size), size * (0.002 + rnd.nextDouble() * 0.004), speck);
    }
    // Dried blood splatter behind the emblem.
    final splat = Paint()..color = bloodDark.withValues(alpha: 0.55);
    final cx = size * 0.62, cy = size * 0.66;
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: size * 0.34, height: size * 0.22), splat);
    for (var i = 0; i < 9; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = size * (0.14 + rnd.nextDouble() * 0.16);
      c.drawCircle(Offset(cx + math.cos(a) * d, cy + math.sin(a) * d * 0.7), size * (0.008 + rnd.nextDouble() * 0.018), splat);
    }
    // Vignette.
    c.drawRect(
      rect,
      Paint()
        ..shader = Gradient.radial(
          Offset(size / 2, size / 2),
          size * 0.72,
          [const Color(0x00000000), const Color(0xAA000000)],
          [0.6, 1],
        ),
    );
  }

  /// The emblem centred at [center] with outer radius [r].
  static void paintEmblem(Canvas c, Offset center, double r) {
    c.save();
    c.translate(center.dx, center.dy);

    // Soft drop shadow under everything.
    final shadow = Paint()
      ..color = const Color(0x99000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.05);

    // Crosshair ring.
    final ring = Paint()
      ..color = blood
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.09;
    c.drawCircle(Offset(r * 0.02, r * 0.04), r * 0.86, Paint()
      ..color = const Color(0x88000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.09
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.03));
    c.drawCircle(Offset.zero, r * 0.86, ring);
    // Tick marks across the ring (gaps where they meet the skull).
    final tick = Paint()
      ..color = blood
      ..strokeWidth = r * 0.09
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final d = Offset(math.cos(a), math.sin(a));
      c.drawLine(d * (r * 0.70), d * (r * 1.0), tick);
    }
    // Tapered drips running off the bottom of the ring.
    final drip = Paint()..color = blood;
    for (final dx in [-0.36, -0.17, 0.3]) {
      final x = r * dx;
      final y0 = math.sqrt(math.max(0, 0.86 * 0.86 - dx * dx)) * r - r * 0.02;
      final len = r * (0.08 + (dx.abs() * 0.3));
      final w = r * 0.045;
      final path = Path()
        ..moveTo(x - w, y0)
        ..quadraticBezierTo(x - w * 0.35, y0 + len * 0.6, x - w * 0.8, y0 + len)
        ..arcToPoint(Offset(x + w * 0.8, y0 + len), radius: Radius.circular(w * 0.8), clockwise: false)
        ..quadraticBezierTo(x + w * 0.35, y0 + len * 0.6, x + w, y0)
        ..close();
      c.drawPath(path, drip);
    }

    // Skull.
    final skullShadow = Path()
      ..addOval(Rect.fromCenter(center: Offset(r * 0.03, -r * 0.08), width: r * 0.98, height: r * 0.9))
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(r * 0.03, r * 0.32), width: r * 0.58, height: r * 0.34), Radius.circular(r * 0.1)));
    c.drawPath(skullShadow, shadow);

    // Skull silhouette: cranium + cheekbones + narrower jaw in one path.
    final skull = Path()
      ..addOval(Rect.fromCenter(center: Offset(0, -r * 0.1), width: r * 0.96, height: r * 0.88))
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, r * 0.12), width: r * 0.78, height: r * 0.26), Radius.circular(r * 0.12)))
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, r * 0.3), width: r * 0.52, height: r * 0.32), Radius.circular(r * 0.1)));
    // Radial shading: lit from the top-left, darker toward the edges.
    c.drawPath(
      skull,
      Paint()
        ..shader = Gradient.radial(
          Offset(-r * 0.18, -r * 0.3),
          r * 0.85,
          [bone, boneShade, const Color(0xFF6E6656)],
          [0, 0.6, 1],
        ),
    );
    c.save();
    c.clipPath(skull);
    // Temple hollows and cheek shadows.
    final hollow = Paint()
      ..color = const Color(0x55000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.05);
    c.drawOval(Rect.fromCenter(center: Offset(-r * 0.47, -r * 0.02), width: r * 0.22, height: r * 0.4), hollow);
    c.drawOval(Rect.fromCenter(center: Offset(r * 0.47, -r * 0.02), width: r * 0.22, height: r * 0.4), hollow);
    c.drawRect(Rect.fromLTWH(-r * 0.5, r * 0.2, r, r * 0.06), hollow);
    // Grime and pitting.
    final rnd = math.Random(5);
    final grime = Paint();
    for (var i = 0; i < 260; i++) {
      grime.color = rnd.nextDouble() < 0.7 ? const Color(0x1A000000) : const Color(0x225A3A20);
      c.drawCircle(Offset((rnd.nextDouble() - 0.5) * r, (rnd.nextDouble() - 0.6) * r), r * (0.003 + rnd.nextDouble() * 0.008), grime);
    }
    c.restore();

    // Eye sockets with depth (dark rim fading to black).
    final dark = Paint()..color = socket;
    for (final sx in [-0.2, 0.2]) {
      final o = Offset(r * sx, r * 0.0);
      c.drawOval(
        Rect.fromCenter(center: o, width: r * 0.29, height: r * 0.26),
        Paint()
          ..shader = Gradient.radial(o, r * 0.16, [const Color(0xFF000000), socket, const Color(0xFF4A3A2E)], [0, 0.75, 1]),
      );
    }
    // Faint red glint deep in one socket.
    c.drawCircle(Offset(r * 0.21, r * 0.01), r * 0.035, Paint()..color = blood.withValues(alpha: 0.9));

    // Nose cavity.
    final nose = Path()
      ..moveTo(0, r * 0.1)
      ..lineTo(-r * 0.07, r * 0.22)
      ..lineTo(r * 0.07, r * 0.22)
      ..close();
    c.drawPath(nose, dark);

    // Teeth.
    final teeth = Paint()
      ..color = socket
      ..strokeWidth = r * 0.025;
    c.drawLine(Offset(-r * 0.2, r * 0.33), Offset(r * 0.2, r * 0.33), teeth);
    for (var i = -2; i <= 2; i++) {
      final x = i * r * 0.08;
      c.drawLine(Offset(x, r * 0.27), Offset(x, r * 0.42), teeth..strokeWidth = r * 0.018);
    }

    // Crack across the cranium.
    final crack = Path()
      ..moveTo(-r * 0.05, -r * 0.53)
      ..lineTo(-r * 0.1, -r * 0.4)
      ..lineTo(-r * 0.02, -r * 0.33)
      ..lineTo(-r * 0.09, -r * 0.2);
    c.drawPath(
        crack,
        Paint()
          ..color = socket
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.022
          ..strokeJoin = StrokeJoin.round);

    // Dried blood streak down from the cracked brow.
    final streak = Path()
      ..moveTo(-r * 0.12, -r * 0.18)
      ..quadraticBezierTo(-r * 0.15, -r * 0.08, -r * 0.13, r * 0.02)
      ..lineTo(-r * 0.1, r * 0.02)
      ..quadraticBezierTo(-r * 0.11, -r * 0.08, -r * 0.08, -r * 0.18)
      ..close();
    c.drawPath(streak, Paint()..color = bloodDark.withValues(alpha: 0.85));

    c.restore();
  }
}
