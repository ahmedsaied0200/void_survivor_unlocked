import 'dart:math' as math;
import 'dart:ui';

import '../../render/ink.dart';

/// Per-frame inputs for drawing the dog.
class DogFrame {
  double walk = 0;

  /// 0..1 how fast it is moving (gallop amount).
  double stride = 0;

  /// 0..1 bite lunge.
  double bite = 0;

  /// 0..1 lying down (knocked out).
  double down = 0;
  double time = 0;
}

/// A shepherd-type dog standing in 3/4 view, facing +x, paws on the ground
/// at the origin.
class DogPainter {
  DogPainter._();

  static const Color tan = Color(0xFFB0824A);
  static const Color saddle = Color(0xFF2A221C);
  static const Color belly = Color(0xFFD0A86E);

  /// Height of the back above the ground, world units.
  static const double height = 30;

  /// [zombie] draws a rotting infected dog: mangy coat, exposed ribs, red
  /// eyes and a bloody mouth. [size] scales the whole body.
  static void paint(Canvas c, Ink ink, DogFrame f, {bool zombie = false, double size = 1}) {
    if (size != 1) {
      c.save();
      c.scale(size);
      paint(c, ink, f, zombie: zombie);
      c.restore();
      return;
    }
    const h = height;
    final tan = zombie ? const Color(0xFF6E5A4A) : DogPainter.tan;
    final saddle = zombie ? const Color(0xFF3A2A24) : DogPainter.saddle;
    final belly = zombie ? const Color(0xFF8A6E5E) : DogPainter.belly;
    const len = h * 1.5;
    final down = f.down;
    c.drawOval(Rect.fromCenter(center: const Offset(2, 0), width: len * 1.25, height: h * 0.28), ink.f(const Color(0x66000000)));
    c.save();
    if (down > 0) {
      // Rolls onto its side.
      c.translate(0, -h * 0.1 * down);
      c.rotate(-down * 0.25);
      c.scale(1, 1 - down * 0.45);
    }
    final gallop = f.stride;
    final ph = f.walk * 1.6;
    final lunge = f.bite * h * 0.25;
    final bodyY = -h * 0.72 + math.sin(ph * 2) * h * 0.04 * gallop;
    final front = Offset(len * 0.3 + lunge, bodyY);
    final back = Offset(-len * 0.32 + lunge * 0.5, bodyY + h * 0.02);
    final legW = h * 0.12;

    void leg(Offset hip, double phase, bool far, bool isFront) {
      final swing = math.sin(phase) * 0.6 * gallop;
      final col = far ? shade(tan, 0.35) : tan;
      final knee = hip + Offset(math.sin(swing) * h * 0.25 + (isFront ? 0 : -h * 0.06), h * 0.3);
      final paw = Offset(knee.dx + math.sin(swing * 1.3) * h * 0.12 + (isFront ? h * 0.04 : h * 0.02), -math.max(0, math.cos(phase)) * h * 0.1 * gallop);
      c.drawLine(hip, knee, ink.s(col, legW * (isFront ? 1 : 1.25)));
      c.drawLine(knee, paw, ink.s(shade(col, 0.1), legW * 0.8));
      c.drawOval(Rect.fromCenter(center: paw + Offset(legW * 0.3, -legW * 0.15), width: legW * 1.4, height: legW * 0.8), ink.f(shade(col, 0.2)));
    }

    // Far legs.
    leg(front + Offset(-h * 0.04, h * 0.05), ph + math.pi, true, true);
    leg(back + Offset(h * 0.04, h * 0.05), ph, true, false);

    // Tail wagging (faster when calm and close).
    final wag = math.sin(f.time * (gallop > 0.3 ? 8 : 14)) * 0.5;
    final tailBase = back + Offset(-h * 0.35, -h * 0.08);
    final tailTip = tailBase + Offset(-h * 0.45, -h * 0.25 + wag * h * 0.3);
    c.drawPath(
        Path()
          ..moveTo(tailBase.dx, tailBase.dy)
          ..quadraticBezierTo(tailBase.dx - h * 0.2, tailBase.dy - h * 0.05, tailTip.dx, tailTip.dy),
        ink.s(tan, h * 0.12));
    c.drawCircle(tailTip, h * 0.05, ink.f(saddle));

    // Body: tan with a dark saddle along the back.
    final body = Rect.fromLTRB(back.dx - h * 0.42, bodyY - h * 0.32, front.dx + h * 0.38, bodyY + h * 0.3);
    c.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(h * 0.3)), ink.f(tan));
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(body, Radius.circular(h * 0.3)));
    c.drawOval(Rect.fromLTRB(body.left + h * 0.05, body.top - h * 0.15, body.right - h * 0.25, body.top + h * 0.32), ink.f(saddle));
    c.drawRect(Rect.fromLTRB(body.left, body.bottom - h * 0.14, body.right, body.bottom), ink.f(belly, 0.8));
    if (zombie) {
      // Torn flank with ribs showing, and mange patches.
      final wound = Rect.fromCenter(center: body.center + Offset(-h * 0.05, h * 0.05), width: h * 0.55, height: h * 0.3);
      c.drawOval(wound, ink.f(const Color(0xFF3A1210)));
      for (var i = 0; i < 4; i++) {
        final x = wound.left + wound.width * (0.15 + i * 0.22);
        c.drawLine(Offset(x, wound.top + 2), Offset(x + 2, wound.bottom - 2), ink.s(const Color(0xFFD8CBB0), h * 0.035));
      }
      c.drawCircle(body.topCenter + Offset(h * 0.3, h * 0.12), h * 0.07, ink.f(const Color(0xFF9A8A7A), 0.7));
    }
    c.restore();
    c.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(h * 0.3)), ink.s(const Color(0xFF000000), 1, 0.35));

    // Near legs.
    leg(front, ph, false, true);
    leg(back, ph + math.pi, false, false);

    // Neck, head, ears, snout.
    final neck = front + Offset(h * 0.25, -h * 0.25);
    final head = neck + Offset(h * 0.28 + lunge * 0.4, -h * 0.18 + f.bite * h * 0.12);
    c.drawLine(front + Offset(h * 0.1, -h * 0.05), neck, ink.s(tan, h * 0.32));
    // Collar with a tag.
    c.drawLine(neck + Offset(-h * 0.1, -h * 0.12), neck + Offset(h * 0.04, h * 0.14), ink.s(const Color(0xFFB02A22), h * 0.08));
    c.drawCircle(neck + Offset(h * 0.06, h * 0.18), h * 0.05, ink.f(const Color(0xFFD4AE45)));
    final skull = Rect.fromCenter(center: head, width: h * 0.48, height: h * 0.42);
    c.drawOval(skull, ink.f(tan));
    c.drawOval(Rect.fromLTRB(skull.left, skull.top, skull.center.dx, skull.bottom), ink.f(saddle, 0.6));
    for (final o in [Offset(-h * 0.08, 0), Offset(h * 0.06, h * 0.02)]) {
      final base = Offset(skull.center.dx + o.dx, skull.top + h * 0.06 + o.dy);
      c.drawPath(
          Path()
            ..moveTo(base.dx - h * 0.07, base.dy)
            ..lineTo(base.dx - h * 0.02, base.dy - h * 0.24)
            ..lineTo(base.dx + h * 0.07, base.dy)
            ..close(),
          ink.f(o.dx < 0 ? shade(saddle, 0.2) : saddle));
    }
    final open = f.bite;
    final snout = Rect.fromLTWH(skull.right - h * 0.1, head.dy - h * 0.06, h * 0.32, h * 0.16);
    c.drawRRect(RRect.fromRectAndRadius(snout, Radius.circular(h * 0.07)), ink.f(belly));
    if (open > 0.05 || zombie) {
      final jaw = Rect.fromLTWH(snout.left + h * 0.04, snout.bottom - h * 0.02, h * 0.26, h * 0.06 + math.max(open, zombie ? 0.4 : 0) * h * 0.1);
      c.drawRRect(RRect.fromRectAndRadius(jaw, Radius.circular(h * 0.04)), ink.f(const Color(0xFF6E1E1A)));
      c.drawLine(Offset(jaw.left + 2, jaw.top + 1), Offset(jaw.right - 2, jaw.top + 1), ink.s(const Color(0xFFE8E2D4), 1));
    }
    c.drawCircle(Offset(snout.right - h * 0.02, snout.top + h * 0.03), h * 0.045, ink.f(const Color(0xFF111111)));
    if (zombie) {
      c.drawCircle(head + Offset(h * 0.06, -h * 0.05), h * 0.08, ink.g(const Color(0xFFE04A3A), 0.8));
      c.drawCircle(head + Offset(h * 0.06, -h * 0.05), h * 0.04, ink.f(const Color(0xFFE04A3A)));
    } else {
      c.drawCircle(head + Offset(h * 0.06, -h * 0.05), h * 0.04, ink.f(down > 0.5 ? saddle : const Color(0xFF1A1208)));
    }
    c.restore();
  }
}
