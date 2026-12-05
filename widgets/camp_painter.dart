import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/config/base_config.dart';

/// Night camp ground behind the buildings: tree line, fence, trodden dirt
/// and a campfire glow. [t] (0..1, looping) animates the fire.
class CampGroundPainter extends CustomPainter {
  CampGroundPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final horizon = h * 0.18;
    // Tree line silhouette.
    final trees = Path()..moveTo(0, horizon + 10);
    final rnd = math.Random(3);
    for (var x = 0.0; x <= w + 20; x += 14 + rnd.nextDouble() * 10) {
      final top = horizon - 6 - rnd.nextDouble() * 22;
      trees
        ..lineTo(x, top)
        ..lineTo(x + 7, horizon + 6);
    }
    trees
      ..lineTo(w, horizon + 12)
      ..lineTo(0, horizon + 12)
      ..close();
    canvas.drawPath(trees, Paint()..color = const Color(0xFF101416));
    // Ground.
    final ground = Rect.fromLTRB(0, horizon + 8, w, h);
    canvas.drawRect(
      ground,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A1C17), Color(0xFF24251D)],
        ).createShader(ground),
    );
    // Fence posts with wire.
    final post = Paint()..color = const Color(0xFF2E2C26);
    final wire = Paint()
      ..color = const Color(0x66A39C88)
      ..strokeWidth = 1;
    for (var x = 6.0; x < w; x += 46) {
      canvas.drawRect(Rect.fromLTWH(x, horizon - 4, 4, 22), post);
    }
    for (final dy in [2.0, 9.0]) {
      canvas.drawLine(Offset(0, horizon + dy), Offset(w, horizon + dy + 1), wire);
    }
    // Campfire glow in the middle of the camp.
    final fire = Offset(w / 2, h * 0.58);
    final flicker = 1 + 0.06 * math.sin(t.value * math.pi * 2 * 9) + 0.04 * math.sin(t.value * math.pi * 2 * 23);
    canvas.drawCircle(
      fire,
      math.min(w, h) * 0.55 * flicker,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0x44E8862E), const Color(0x00E8862E)])
            .createShader(Rect.fromCircle(center: fire, radius: math.min(w, h) * 0.55 * flicker)),
    );
    // Logs and flames.
    final log = Paint()
      ..color = const Color(0xFF3A2A1C)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(fire + const Offset(-14, 6), fire + const Offset(14, 2), log);
    canvas.drawLine(fire + const Offset(-12, 2), fire + const Offset(12, 7), log);
    for (var i = 0; i < 3; i++) {
      final ph = t.value * math.pi * 2 * (6 + i * 2) + i;
      final fh = 14 + 6 * math.sin(ph);
      final path = Path()
        ..moveTo(fire.dx - 7 + i * 7 - 5, fire.dy + 2)
        ..quadraticBezierTo(fire.dx - 7 + i * 7 + 2 * math.sin(ph), fire.dy - fh, fire.dx - 7 + i * 7, fire.dy - fh - 4)
        ..quadraticBezierTo(fire.dx - 7 + i * 7 + 3, fire.dy - fh * 0.5, fire.dx - 7 + i * 7 + 5, fire.dy + 2)
        ..close();
      canvas.drawPath(path, Paint()..color = [const Color(0xFFC0392B), const Color(0xFFE8862E), const Color(0xFFF2C14E)][i]);
    }
  }

  @override
  bool shouldRepaint(CampGroundPainter old) => false;
}

/// One camp building, standing on the bottom edge of its box.
class BuildingPainter extends CustomPainter {
  BuildingPainter(this.id, {this.level = 0, this.t});
  final BuildingId id;
  final int level;
  final Animation<double>? t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final s = math.min(w / 1.6, h);
    canvas.save();
    canvas.translate(w / 2, h);
    canvas.scale(s / 100);
    // Shadow.
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 0), width: 150, height: 14), Paint()..color = const Color(0x66000000));
    switch (id) {
      case BuildingId.armory:
        _armory(canvas);
      case BuildingId.barracks:
        _barracks(canvas);
      case BuildingId.quarters:
        _quarters(canvas);
      case BuildingId.kennel:
        _kennel(canvas);
      case BuildingId.command:
        _command(canvas);
      case BuildingId.radio:
        _radio(canvas);
    }
    // Upgrades add sandbags in front.
    final bag = Paint()..color = const Color(0xFF6E6248);
    for (var i = 0; i < level; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(-56.0 + i * 14, -4), width: 14, height: 8), const Radius.circular(4)),
        bag,
      );
    }
    canvas.restore();
  }

  Paint _f(int c) => Paint()..color = Color(c);
  Paint _s(int c, double w) => Paint()
    ..color = Color(c)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  /// Warm lit window.
  void _window(Canvas c, Rect r) {
    c.drawRect(r, _f(0xFFE8B04A));
    c.drawRect(
      r.inflate(4),
      Paint()
        ..color = const Color(0x33E8B04A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  void _armory(Canvas c) {
    // Corrugated metal shed.
    final body = Rect.fromLTRB(-60, -62, 60, 0);
    c.drawRect(body, _f(0xFF4A4E48));
    for (var x = -56.0; x < 60; x += 8) {
      c.drawLine(Offset(x, -62), Offset(x, 0), _s(0xFF3A3E38, 2));
    }
    c.drawPath(
      Path()
        ..moveTo(-68, -60)
        ..lineTo(0, -84)
        ..lineTo(68, -60)
        ..close(),
      _f(0xFF5E5A4E),
    );
    // Roller door with stripes.
    c.drawRect(const Rect.fromLTRB(-28, -40, 28, 0), _f(0xFF2A2C28));
    for (var y = -36.0; y < 0; y += 6) {
      c.drawLine(Offset(-28, y), Offset(28, y), _s(0xFF3A3C38, 1.5));
    }
    c.drawRect(const Rect.fromLTRB(-28, -44, 28, -40), _f(0xFFD4AE45));
    // Crates.
    c.drawRect(const Rect.fromLTRB(36, -18, 58, 0), _f(0xFF6E5A3A));
    c.drawLine(const Offset(36, -18), const Offset(58, 0), _s(0xFF4E3E26, 2));
    c.drawRect(const Rect.fromLTRB(-58, -14, -40, 0), _f(0xFF5E6A3A));
  }

  void _barracks(Canvas c) {
    // Long canvas tent.
    c.drawPath(
      Path()
        ..moveTo(-70, 0)
        ..lineTo(-50, -58)
        ..lineTo(50, -58)
        ..lineTo(70, 0)
        ..close(),
      _f(0xFF5A6038),
    );
    c.drawPath(
      Path()
        ..moveTo(-70, 0)
        ..lineTo(-50, -58)
        ..lineTo(-30, 0)
        ..close(),
      _f(0xFF4A5030),
    );
    c.drawLine(const Offset(-50, -58), const Offset(50, -58), _s(0xFF3A3E24, 3));
    // Open flap with light.
    c.drawPath(
      Path()
        ..moveTo(-6, 0)
        ..lineTo(10, -40)
        ..lineTo(26, 0)
        ..close(),
      _f(0xFFE8B04A),
    );
    // Flag.
    c.drawLine(const Offset(50, -58), const Offset(50, -92), _s(0xFF2A2A26, 2.5));
    c.drawPath(
      Path()
        ..moveTo(50, -92)
        ..lineTo(74, -86)
        ..lineTo(50, -80)
        ..close(),
      _f(0xFF8A2A22),
    );
  }

  void _quarters(Canvas c) {
    // Shipping container turned into lockers.
    c.drawRect(const Rect.fromLTRB(-62, -52, 62, 0), _f(0xFF3F5A4E));
    for (var x = -58.0; x < 62; x += 7) {
      c.drawLine(Offset(x, -50), Offset(x, -2), _s(0xFF324A40, 2));
    }
    c.drawRect(const Rect.fromLTRB(-62, -56, 62, -52), _f(0xFF2A3E36));
    _window(c, const Rect.fromLTRB(-40, -38, -18, -22));
    _window(c, const Rect.fromLTRB(18, -38, 40, -22));
    c.drawRect(const Rect.fromLTRB(-8, -40, 8, 0), _f(0xFF22302A));
    // Laundry line.
    c.drawLine(const Offset(-62, -56), const Offset(-82, -40), _s(0xFF2A2A26, 1.5));
    c.drawRect(const Rect.fromLTRB(-76, -46, -70, -36), _f(0xFF8A8270));
  }

  void _kennel(Canvas c) {
    // Dog house + fenced run.
    c.drawRect(const Rect.fromLTRB(-40, -40, 20, 0), _f(0xFF7A5A3A));
    c.drawPath(
      Path()
        ..moveTo(-48, -38)
        ..lineTo(-10, -66)
        ..lineTo(28, -38)
        ..close(),
      _f(0xFF5A3E26),
    );
    c.drawPath(
      Path()
        ..moveTo(-22, 0)
        ..lineTo(-22, -18)
        ..arcToPoint(const Offset(2, -18), radius: const Radius.circular(12))
        ..lineTo(2, 0)
        ..close(),
      _f(0xFF1E1610),
    );
    for (var x = 28.0; x <= 70; x += 8) {
      c.drawLine(Offset(x, 0), Offset(x, -26), _s(0xFF6A6A60, 2));
    }
    c.drawLine(const Offset(28, -24), const Offset(70, -24), _s(0xFF6A6A60, 2));
    // Bowl and bone.
    c.drawOval(const Rect.fromLTRB(36, -6, 52, 0), _f(0xFFB02A22));
    c.drawLine(const Offset(54, -3), const Offset(64, -3), _s(0xFFE8E2D4, 3));
  }

  void _command(Canvas c) {
    // Big command tent with a table and map light.
    c.drawPath(
      Path()
        ..moveTo(-66, 0)
        ..lineTo(0, -70)
        ..lineTo(66, 0)
        ..close(),
      _f(0xFF4E4A3E),
    );
    c.drawPath(
      Path()
        ..moveTo(0, -70)
        ..lineTo(66, 0)
        ..lineTo(20, 0)
        ..close(),
      _f(0xFF3E3A30),
    );
    c.drawPath(
      Path()
        ..moveTo(-24, 0)
        ..lineTo(0, -42)
        ..lineTo(24, 0)
        ..close(),
      _f(0xFFE8B04A),
    );
    c.drawRect(const Rect.fromLTRB(-14, -12, 14, -8), _f(0xFF3A2A1C));
    // Red banner and antenna.
    c.drawLine(const Offset(0, -70), const Offset(0, -96), _s(0xFF2A2A26, 2));
    c.drawRect(const Rect.fromLTRB(0, -96, 20, -84), _f(0xFFC0342C));
  }

  void _radio(Canvas c) {
    // Lattice tower with a blinking light and a hut.
    c.drawRect(const Rect.fromLTRB(-50, -30, -6, 0), _f(0xFF4A4E48));
    _window(c, const Rect.fromLTRB(-40, -22, -26, -12));
    final leg = _s(0xFF8A8E88, 3);
    c.drawLine(const Offset(10, 0), const Offset(24, -96), leg);
    c.drawLine(const Offset(40, 0), const Offset(26, -96), leg);
    final brace = _s(0xFF6A6E68, 1.5);
    for (var y = 0.0; y > -90; y -= 16) {
      final k = -y / 96;
      final l = 10 + 14 * k, r = 40 - 14 * k;
      final k2 = (-(y - 16)) / 96;
      final l2 = 10 + 14 * k2, r2 = 40 - 14 * k2;
      c.drawLine(Offset(l, y), Offset(r2, y - 16), brace);
      c.drawLine(Offset(r, y), Offset(l2, y - 16), brace);
    }
    final blink = t == null || math.sin(t!.value * math.pi * 2 * 12) > 0;
    c.drawCircle(const Offset(25, -100), 4, _f(blink ? 0xFFE04A3A : 0xFF5A1E18));
    if (blink) {
      c.drawCircle(
        const Offset(25, -100),
        10,
        Paint()
          ..color = const Color(0x66E04A3A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    // Dish.
    c.drawArc(const Rect.fromLTRB(-46, -46, -24, -30), math.pi * 0.9, math.pi * 1.1, false, _s(0xFFB8C4CC, 3));
  }

  @override
  bool shouldRepaint(BuildingPainter old) => old.level != level || old.id != id || t != null;
}
