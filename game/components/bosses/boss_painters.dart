import 'dart:math' as math;
import 'dart:ui';

import '../../../core/theme/palette.dart';
import '../../../core/utils/math_utils.dart';
import '../../render/humanoid.dart';
import '../../render/ink.dart';

/// Shared per-frame inputs for drawing a boss standing in 3/4 view, facing
/// +x with the feet at the origin.
class BossFrame {
  double height = 100;
  double time = 0;
  double walk = 0;
  double stride = 0;
  Color accent = Palette.red;
}

/// Procedural art for the six bosses. Kept apart from the boss AI so the
/// behaviour files only describe attacks.
class BossPainters {
  BossPainters._();

  static final HumanPose _pose = HumanPose();
  static final Map<String, HumanLook> _looks = {};

  static HumanLook _look(String key, HumanLook Function() build) => _looks.putIfAbsent(key, build);

  static HumanPose _base(BossFrame f, {double strideScale = 0.7}) => _pose
    ..reset()
    ..walk = f.walk
    ..stride = f.stride * strideScale;

  static void _orb(Canvas c, Ink ink, Offset at, double r, Color col, [double a = 1]) {
    c.drawCircle(at, r * 1.9, ink.g(col, 0.55 * a));
    c.drawCircle(at, r, ink.f(light(col, 0.35), a));
    c.drawCircle(at + Offset(-r * 0.3, -r * 0.3), r * 0.35, ink.f(Palette.white, 0.7 * a));
  }

  static Path _spike(Offset base, double angle, double len, double width) {
    final tip = base + Offset(math.cos(angle), math.sin(angle)) * len;
    final n = Offset(-math.sin(angle), math.cos(angle)) * width;
    return Path()
      ..moveTo(base.dx + n.dx, base.dy + n.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(base.dx - n.dx, base.dy - n.dy)
      ..close();
  }

  // ------------------------------------------------------- abomination

  static void abomination(Canvas c, Ink ink, BossFrame f, {required double armRaise, required double bothRaise, required double chargeLean}) {
    final h = f.height;
    final look = _look(
      'abom',
      () => HumanLook(
        height: h,
        skin: const Color(0xFF8A5A52),
        shirt: const Color(0xFF6E2E2A),
        pants: const Color(0xFF3A2422),
        shoes: const Color(0xFF2A1A18),
        bulk: 1.9,
        headScale: 0.62,
        armScale: 1.3,
        armThick: 1.75,
        legThick: 1.45,
        legScale: 0.9,
        belly: 0.5,
        bareArms: true,
        torn: true,
        ribs: true,
        zombieFace: true,
        eye: f.accent,
        glowEyes: true,
      ),
    );
    final rRaise = math.max(armRaise, bothRaise);
    final p = _base(f)
      ..lean = 0.3 + chargeLean * 0.35
      ..frontArm = lerpDouble(0.5, math.pi - 0.3, rRaise)
      ..backArm = lerpDouble(0.3, math.pi - 0.2, bothRaise)
      ..frontElbow = lerpDouble(0.3, -0.4, rRaise)
      ..backElbow = lerpDouble(0.35, -0.4, bothRaise)
      ..headForward = h * 0.03
      ..jaw = 0.4 + 0.4 * rRaise;
    final breathe = math.sin(f.time * 2.2);
    Humanoid.paint(
      c,
      ink,
      look,
      p,
      shadow: false,
      behind: (c, j) {
        // Tumorous growths bulging out of the back.
        for (var i = 0; i < 5; i++) {
          final pos = Offset.lerp(j.backShoulder, j.backHip, 0.05 + i * 0.2)! + Offset(-j.shoulderWidth * (0.25 + (i % 2) * 0.2), 0);
          final rr = h * (0.07 + (i % 3) * 0.02) * (1 + breathe * 0.04);
          c.drawCircle(pos, rr, ink.f(const Color(0xFF9A6058)));
          c.drawCircle(pos + Offset(rr * 0.25, -rr * 0.3), rr * 0.45, ink.f(const Color(0xFFB07068), 0.8));
          c.drawLine(pos + Offset(-rr * 0.6, 0), pos + Offset(rr * 0.3, rr * 0.5), ink.s(const Color(0xFF5E1A16), 1.2, 0.8));
        }
        // Bone spikes on the shoulder.
        for (var i = 0; i < 3; i++) {
          c.drawPath(_spike(j.backShoulder + Offset(i * h * 0.03, -h * 0.01), -2.0 + i * 0.35, h * 0.11, h * 0.018),
              ink.f(const Color(0xFFD8CBB0)));
        }
      },
      overTorso: (c, j) {
        // Stitched wound and a small mutated third arm.
        final a = j.chest + Offset(-j.shoulderWidth * 0.2, j.torsoLength * 0.05);
        final b = j.belly + Offset(j.shoulderWidth * 0.1, 0);
        c.drawLine(a, b, ink.s(const Color(0xFF3A0A08), 2.2));
        for (var i = 1; i < 6; i++) {
          final m = Offset.lerp(a, b, i / 6)!;
          c.drawLine(m + const Offset(-3, -1), m + const Offset(3, 1), ink.s(const Color(0xFFD8CBB0), 1));
        }
        final root = j.belly + Offset(j.shoulderWidth * 0.5, -j.torsoLength * 0.1);
        final wig = math.sin(f.time * 6) * 0.3;
        final elbow = root + Offset(math.cos(0.4 + wig), math.sin(0.4 + wig)) * h * 0.12;
        final hand = elbow + Offset(math.cos(1.1 - wig), math.sin(1.1 - wig)) * h * 0.1;
        c.drawLine(root, elbow, ink.s(const Color(0xFF7A4A44), h * 0.04));
        c.drawLine(elbow, hand, ink.s(const Color(0xFF6A3A34), h * 0.032));
        for (var k = -1; k <= 1; k++) {
          c.drawLine(hand, hand + Offset(h * 0.035, k * h * 0.02 + h * 0.02), ink.s(const Color(0xFFD8CBB0), 1.4));
        }
      },
      front: (c, j) {
        c.drawCircle(j.frontHand, j.armWidth * 0.7, ink.f(const Color(0xFF8A5A52)));
        for (var k = -1; k <= 1; k++) {
          c.drawLine(j.frontHand + Offset(j.armWidth * 0.5, k * j.armWidth * 0.4),
              j.frontHand + Offset(j.armWidth * 1.3, k * j.armWidth * 0.5), ink.s(const Color(0xFFD8CBB0), 2.2));
        }
      },
    );
  }

  // ------------------------------------------------------- plague queen

  static void plagueQueen(Canvas c, Ink ink, BossFrame f, {required double cast}) {
    final h = f.height;
    final look = _look(
      'queen',
      () => HumanLook(
        height: h,
        skin: const Color(0xFF9AA67A),
        shirt: const Color(0xFF3A5028),
        pants: const Color(0xFF2A4020),
        robe: const Color(0xFF2A4020),
        hair: const Color(0xFF1E2418),
        bulk: 1.15,
        armScale: 1.3,
        armThick: 0.8,
        zombieFace: true,
        eye: f.accent,
        glowEyes: true,
      ),
    );
    final sway = math.sin(f.time * 2) * 0.06;
    final p = _base(f, strideScale: 0.4)
      ..lean = 0.04 + sway
      ..frontArm = lerpDouble(0.25, 2.5, cast)
      ..backArm = lerpDouble(0.1, 2.3, cast)
      ..frontElbow = lerpDouble(0.5, -0.25, cast)
      ..backElbow = lerpDouble(0.5, -0.25, cast)
      ..headTilt = sway * 0.6
      ..jaw = 0.15 + cast * 0.5;
    Humanoid.paint(
      c,
      ink,
      look,
      p,
      shadow: false,
      behind: (c, j) {
        // Gown train dragging on the ground behind her.
        c.drawOval(Rect.fromCenter(center: Offset(-h * 0.3, -h * 0.02), width: h * 0.55, height: h * 0.1), ink.f(const Color(0xFF223618)));
        // Pulsing infection sacs on the back.
        for (var i = 0; i < 4; i++) {
          final g = 1 + 0.12 * math.sin(f.time * 3 + i * 2) + cast * 0.15;
          final pos = Offset.lerp(j.backShoulder, j.backHip, 0.1 + i * 0.25)! + Offset(-j.shoulderWidth * 0.5, 0);
          final rr = h * 0.045 * g;
          c.drawCircle(pos, rr, ink.f(f.accent, 0.9));
          c.drawCircle(pos + Offset(-rr * 0.3, -rr * 0.3), rr * 0.3, ink.f(Palette.white, 0.45));
        }
      },
      overTorso: (c, j) {
        // Veins of infection spreading over the bodice.
        for (var i = 0; i < 3; i++) {
          final a = j.chest + Offset(j.shoulderWidth * (-0.2 + i * 0.25), 0);
          c.drawLine(a, a + Offset(j.shoulderWidth * 0.1, j.torsoLength * 0.6), ink.s(f.accent, 1.2, 0.6));
        }
      },
      onHead: (c, j) {
        // Crown of growths with glowing tips.
        final hr = j.headRadius;
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + (i - 2) * 0.38;
          final base = j.head + Offset(math.cos(a) * hr * 0.85, math.sin(a) * hr * 0.85);
          final len = hr * (1.2 + (i == 2 ? 0.6 : 0) + 0.1 * math.sin(f.time * 2 + i));
          c.drawPath(_spike(base, a, len, hr * 0.18), ink.f(const Color(0xFF4A5A30)));
          final tip = base + Offset(math.cos(a), math.sin(a)) * len;
          final g = 0.6 + 0.4 * math.sin(f.time * 3.2 + i) + cast * 0.4;
          c.drawCircle(tip, hr * 0.32, ink.g(f.accent, 0.8 * g.clamp(0.0, 1.0)));
          c.drawCircle(tip, hr * 0.16, ink.f(light(f.accent, 0.3)));
        }
      },
      front: (c, j) {
        if (cast > 0.05) {
          _orb(c, ink, j.frontHand, h * 0.04 * (0.5 + cast), f.accent, cast);
          _orb(c, ink, j.backHand, h * 0.035 * (0.5 + cast), f.accent, cast * 0.8);
        }
      },
    );
  }

  // ----------------------------------------------------------- colossus

  static void colossus(Canvas c, Ink ink, BossFrame f, {required double raise, required double crouch, required double shield}) {
    final h = f.height;
    final look = _look(
      'colossus',
      () => HumanLook(
        height: h,
        skin: const Color(0xFF7A6E66),
        shirt: const Color(0xFF4A4A48),
        pants: const Color(0xFF3A3836),
        shoes: const Color(0xFF262422),
        gloves: const Color(0xFF55524E),
        bulk: 1.85,
        headScale: 0.62,
        armScale: 1.2,
        armThick: 1.85,
        legThick: 1.6,
        eye: f.accent,
        glowEyes: true,
      ),
    );
    final shieldOn = shield > 0;
    final p = _base(f, strideScale: 0.6)
      ..walk = f.walk * 0.8
      ..crouch = crouch * h * 0.1
      ..lean = 0.15 + crouch * 0.2
      ..frontArm = lerpDouble(0.4, math.pi - 0.3, raise)
      ..frontElbow = lerpDouble(0.3, -0.35, raise)
      ..backArm = shieldOn ? 1.25 : lerpDouble(0.2, math.pi - 0.2, raise)
      ..backElbow = shieldOn ? 0.15 : lerpDouble(0.3, -0.35, raise);
    Humanoid.paint(
      c,
      ink,
      look,
      p,
      shadow: false,
      overTorso: (c, j) {
        final w = j.shoulderWidth, t = j.torsoLength;
        // Chest plate with rivets and a glowing seam.
        final plate = Rect.fromCenter(center: j.chest + Offset(w * 0.1, t * 0.18), width: w * 1.5, height: t * 0.7);
        final rr = RRect.fromRectAndRadius(plate, Radius.circular(w * 0.2));
        c.drawRRect(rr, ink.f(const Color(0xFF5E5A54)));
        c.drawRect(Rect.fromLTWH(plate.left, plate.top, plate.width * 0.3, plate.height), ink.f(const Color(0xFF3E3A36)));
        c.drawLine(plate.topCenter + Offset(w * 0.1, 3), plate.bottomCenter + Offset(w * 0.1, -3), ink.s(f.accent, 2, 0.7));
        for (var i = 0; i < 4; i++) {
          c.drawCircle(Offset(plate.left + plate.width * (0.2 + (i % 2) * 0.6), plate.top + plate.height * (0.2 + (i ~/ 2) * 0.6)), 2,
              ink.f(const Color(0xFF8A857A)));
        }
        c.drawRRect(rr, ink.s(const Color(0xFF000000), 1, 0.4));
        // Pauldrons.
        for (final s in [j.backShoulder, j.frontShoulder]) {
          final pr = Rect.fromCenter(center: s + Offset(0, -h * 0.01), width: w * 0.85, height: w * 0.6);
          c.drawOval(pr, ink.f(s == j.backShoulder ? const Color(0xFF45423E) : const Color(0xFF6A665E)));
          c.drawOval(pr, ink.s(const Color(0xFF000000), 1, 0.4));
        }
      },
      onHead: (c, j) {
        final hr = j.headRadius;
        final helm = Rect.fromCenter(center: j.head + Offset(0, -hr * 0.1), width: hr * 2.4, height: hr * 2.5);
        c.drawRRect(RRect.fromRectAndRadius(helm, Radius.circular(hr * 0.7)), ink.f(const Color(0xFF5E5A54)));
        c.drawRect(Rect.fromLTWH(helm.left, helm.top, helm.width * 0.35, helm.height), ink.f(const Color(0xFF3E3A36), 0.8));
        // Glowing visor slit.
        final slit = Rect.fromLTWH(helm.left + helm.width * 0.35, helm.top + helm.height * 0.4, helm.width * 0.6, hr * 0.28);
        c.drawRect(slit.inflate(2), ink.g(f.accent, 0.8));
        c.drawRect(slit, ink.f(light(f.accent, 0.3)));
      },
      front: (c, j) {
        c.drawCircle(j.frontHand, j.armWidth * 0.62, ink.f(const Color(0xFF6A665E)));
        if (shieldOn) {
          // Tower shield held out in front.
          final center = j.backHand + Offset(j.armWidth * 0.8, h * 0.05);
          final sr = Rect.fromCenter(center: center, width: h * 0.16, height: h * 0.6);
          final rr = RRect.fromRectAndRadius(sr, Radius.circular(h * 0.03));
          c.drawRRect(rr, ink.f(const Color(0xFF4E4A44)));
          c.drawRect(Rect.fromLTWH(sr.left, sr.top, sr.width * 0.35, sr.height), ink.f(const Color(0xFF38342F)));
          c.drawRRect(rr.deflate(3), ink.s(f.accent, 2.5, 0.5 + 0.4 * shield.clamp(0.0, 1.0)));
          c.drawRRect(rr, ink.s(const Color(0xFF000000), 1.2, 0.5));
        }
      },
    );
  }

  // ---------------------------------------------------------- nightmare

  static void nightmare(Canvas c, Ink ink, BossFrame f, {required double slash, required bool real}) {
    final h = f.height;
    final look = _look(
      real ? 'night' : 'night-clone',
      () => HumanLook(
        height: h,
        skin: const Color(0xFF1A1426),
        shirt: const Color(0xFF15111F),
        pants: const Color(0xFF120E1C),
        shoes: const Color(0xFF0A080E),
        bulk: 0.8,
        armScale: 1.55,
        armThick: 0.7,
        legScale: 1.12,
        zombieFace: true,
        eye: real ? f.accent : shade(f.accent, 0.35),
        glowEyes: true,
      ),
    );
    final twitch = math.sin(f.time * 11) * 0.05;
    final p = _base(f, strideScale: 0.9)
      ..lean = 0.35 + twitch
      ..headForward = h * 0.04
      ..headTilt = twitch * 2
      ..frontArm = lerpDouble(0.9, 1.75, slash)
      ..frontElbow = lerpDouble(0.6, 0, slash)
      ..backArm = lerpDouble(0.6, 1.5, slash)
      ..backElbow = lerpDouble(0.6, 0.05, slash)
      ..jaw = 0.3 + slash * 0.5;
    void claws(Canvas c, Offset hand, double angle) {
      for (var k = -1; k <= 1; k++) {
        final a = angle + k * 0.18;
        c.drawLine(hand, hand + Offset(math.cos(a), math.sin(a)) * h * 0.13, ink.s(f.accent, 1.8, 0.9));
      }
    }

    Humanoid.paint(
      c,
      ink,
      look,
      p,
      shadow: false,
      behind: (c, j) {
        // Shadow wisps rising from the shoulders.
        for (var i = 0; i < 5; i++) {
          final t = (f.time * 0.8 + i * 0.21) % 1.0;
          final base = Offset.lerp(j.backShoulder, j.frontShoulder, i / 4)!;
          final pos = base + Offset(-h * 0.08 * t, -h * 0.25 * t);
          c.drawCircle(pos, h * 0.05 * (1 - t), ink.f(const Color(0xFF0E0A16), 0.5 * (1 - t)));
        }
        claws(c, j.backHand, p.backArm > 1.2 ? 0.1 : 1.2);
      },
      front: (c, j) => claws(c, j.frontHand, lerpDouble(1.1, 0.05, slash)),
    );
  }

  // -------------------------------------------------------- necromancer

  static void necromancer(Canvas c, Ink ink, BossFrame f, {required double cast, required bool draining}) {
    final h = f.height;
    final look = _look(
      'necro',
      () => HumanLook(
        height: h,
        skin: const Color(0xFF8090A0),
        shirt: const Color(0xFF2A3450),
        pants: const Color(0xFF1E2840),
        robe: const Color(0xFF1E2840),
        bulk: 1.05,
        armScale: 1.25,
        armThick: 0.8,
        zombieFace: true,
        eye: f.accent,
        glowEyes: true,
      ),
    );
    final hover = math.sin(f.time * 1.8);
    final p = _base(f, strideScale: 0.3)
      ..crouch = -h * 0.03 * (1 + hover)
      ..lean = 0.05
      ..frontArm = lerpDouble(0.55, 2.6, cast)
      ..frontElbow = lerpDouble(0.5, -0.2, cast)
      ..backArm = lerpDouble(0.2, 1.5, math.max(cast, draining ? 1 : 0))
      ..backElbow = lerpDouble(0.5, 0.1, cast);
    Humanoid.paint(
      c,
      ink,
      look,
      p,
      shadow: false,
      behind: (c, j) {
        // Writhing appendages from the back.
        for (var i = 0; i < 3; i++) {
          final root = Offset.lerp(j.backShoulder, j.backHip, 0.2 + i * 0.25)!;
          final path = Path()..moveTo(root.dx, root.dy);
          var pt = root;
          for (var k = 1; k <= 5; k++) {
            final a = math.pi + 0.5 - i * 0.4 + math.sin(f.time * 2.5 + k * 0.9 + i) * 0.35;
            pt = pt + Offset(math.cos(a), math.sin(a)) * h * 0.06;
            path.lineTo(pt.dx, pt.dy);
          }
          c.drawPath(path, ink.s(const Color(0xFF26304A), h * 0.025 - i * 0.6));
          c.drawCircle(pt, h * 0.012, ink.f(f.accent, 0.7));
        }
      },
      onHead: (c, j) {
        // Deep hood leaving only the eyes visible.
        final hr = j.headRadius;
        final hood = Path()
          ..moveTo(j.head.dx - hr * 1.3, j.head.dy + hr * 1.3)
          ..quadraticBezierTo(j.head.dx - hr * 1.5, j.head.dy - hr * 1.8, j.head.dx + hr * 0.6, j.head.dy - hr * 1.5)
          ..quadraticBezierTo(j.head.dx + hr * 1.4, j.head.dy - hr * 0.8, j.head.dx + hr * 1.2, j.head.dy + hr * 1.2)
          ..close();
        c.drawPath(hood, ink.f(const Color(0xFF18203A)));
        c.drawOval(Rect.fromCenter(center: j.head + Offset(hr * 0.35, hr * 0.15), width: hr * 1.3, height: hr * 1.6),
            ink.f(const Color(0xFF06080E)));
        for (final o in [Offset(hr * 0.6, 0), Offset(hr * 0.15, 0)]) {
          c.drawCircle(j.head + o, hr * 0.25, ink.g(f.accent, 0.8));
          c.drawCircle(j.head + o, hr * 0.11, ink.f(light(f.accent, 0.4)));
        }
      },
      front: (c, j) {
        // Staff with a glowing skull orb.
        final up = Offset(math.sin(p.frontArm * 0.25) * 0.25, -1);
        final top = j.frontHand + up * h * 0.38;
        final bottom = j.frontHand - up * h * 0.32;
        c.drawLine(bottom, top, ink.s(const Color(0xFF3A2A1C), h * 0.022));
        final g = (0.6 + 0.4 * math.sin(f.time * 4) + cast * 0.6).clamp(0.0, 1.6);
        _orb(c, ink, top, h * 0.035 * (1 + cast * 0.4), f.accent, (g / 1.6).clamp(0.3, 1.0));
        c.drawCircle(j.frontHand, j.armWidth * 0.55, ink.f(const Color(0xFF8090A0)));
        if (draining || cast > 0.2) _orb(c, ink, j.backHand, h * 0.03, f.accent, draining ? 1 : cast);
      },
    );
  }

  // ---------------------------------------------------------- void titan

  static void voidTitan(Canvas c, Ink ink, BossFrame f,
      {required double slamRaise, required double charge, required double coreOpen, required int phase}) {
    final h = f.height;
    final look = _look(
      'titan',
      () => HumanLook(
        height: h,
        skin: const Color(0xFF2A2236),
        shirt: const Color(0xFF1E1828),
        pants: const Color(0xFF16121E),
        shoes: const Color(0xFF0E0C14),
        bulk: 1.8,
        headScale: 0.68,
        armScale: 1.25,
        armThick: 1.8,
        legThick: 1.55,
        bareArms: true,
        eye: f.accent,
        glowEyes: true,
      ),
    );
    final pulse = 0.5 + 0.5 * math.sin(f.time * 3);
    final p = _base(f, strideScale: 0.55)
      ..walk = f.walk * 0.7
      ..lean = 0.12 + charge * 0.3
      ..frontArm = lerpDouble(0.35, math.pi - 0.25, slamRaise)
      ..frontElbow = lerpDouble(0.3, -0.35, slamRaise)
      ..backArm = lerpDouble(0.2, math.pi - 0.2, slamRaise)
      ..backElbow = lerpDouble(0.3, -0.35, slamRaise)
      ..jaw = charge * 0.6;
    Humanoid.paint(
      c,
      ink,
      look,
      p,
      shadow: false,
      behind: (c, j) {
        // Energy halo and orbiting shards behind the shoulders.
        final center = j.head + Offset(-h * 0.04, h * 0.02);
        final ring = Rect.fromCenter(center: center, width: h * 0.55, height: h * 0.42);
        c.drawOval(ring, ink.s(f.accent, 4, 0.25 + 0.25 * pulse));
        c.drawOval(ring.deflate(5), ink.s(light(f.accent, 0.3), 1.5, 0.5));
        final shards = 3 + phase;
        for (var i = 0; i < shards; i++) {
          final a = f.time * 0.9 + i * math.pi * 2 / shards;
          final pos = center + Offset(math.cos(a) * ring.width * 0.55, math.sin(a) * ring.height * 0.55);
          c.drawPath(_spike(pos, a + math.pi / 2, h * 0.05, h * 0.015), ink.f(const Color(0xFF4A3A5E)));
        }
      },
      overTorso: (c, j) {
        final w = j.shoulderWidth, t = j.torsoLength;
        // Glowing cracks across the body.
        final crack = ink.s(f.accent, 1.6, 0.5 + 0.4 * pulse);
        c.drawLine(j.chest + Offset(-w * 0.6, -t * 0.1), j.chest + Offset(-w * 0.1, t * 0.3), crack);
        c.drawLine(j.chest + Offset(-w * 0.1, t * 0.3), j.belly + Offset(-w * 0.3, 0), crack);
        c.drawLine(j.chest + Offset(w * 0.5, -t * 0.05), j.chest + Offset(w * 0.2, t * 0.35), crack);
        // Core in the chest; plates part when it is exposed.
        final core = j.chest + Offset(w * 0.15, t * 0.2);
        final open = coreOpen;
        final cr = h * (0.035 + 0.03 * open);
        c.drawCircle(core, cr * 2.2, ink.g(f.accent, 0.35 + 0.5 * open));
        c.drawCircle(core, cr, ink.f(Color.lerp(f.accent, Palette.white, 0.3 + 0.5 * open)!));
        for (final s in [-1.0, 1.0]) {
          final plate = Rect.fromCenter(center: core + Offset(s * (cr * 0.6 + open * cr * 1.2), 0), width: cr * 1.3, height: cr * 2.6);
          c.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(cr * 0.3)), ink.f(const Color(0xFF3A2E4A)));
        }
      },
      front: (c, j) {
        c.drawCircle(j.frontHand, j.armWidth * 0.65, ink.f(const Color(0xFF2A2236)));
        c.drawCircle(j.frontHand, j.armWidth * 0.95, ink.g(f.accent, 0.3 + 0.4 * math.max(charge, slamRaise)));
      },
    );
  }
}
