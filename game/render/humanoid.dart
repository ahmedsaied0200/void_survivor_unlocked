import 'dart:math' as math;
import 'dart:ui';

import 'ink.dart';

/// What a standing figure looks like. All sizes derive from [height] (feet
/// to crown, in world units), so the same look scales to any character.
class HumanLook {
  const HumanLook({
    required this.height,
    required this.skin,
    required this.shirt,
    required this.pants,
    this.shoes = const Color(0xFF221E1A),
    this.hair,
    this.eye = const Color(0xFF1A1414),
    this.glowEyes = false,
    this.bulk = 1,
    this.headScale = 1,
    this.armScale = 1,
    this.armThick = 1,
    this.legScale = 1,
    this.legThick = 1,
    this.torn = false,
    this.belly = 0,
    this.robe,
    this.bareArms = false,
    this.zombieFace = false,
    this.ribs = false,
    this.gloves,
  });

  /// Hand colour (null = bare skin).
  final Color? gloves;

  final double height;
  final Color skin;
  final Color shirt;
  final Color pants;
  final Color shoes;
  final Color? hair;
  final Color eye;
  final bool glowEyes;

  /// Width multiplier (1 = average, 1.7 = hulking brute).
  final double bulk;
  final double headScale;
  final double armScale;
  final double armThick;
  final double legScale;
  final double legThick;

  /// Ragged clothing with blood stains.
  final bool torn;

  /// 0..1 swollen belly pushing the shirt forward.
  final double belly;

  /// Long robe/gown that hides the legs (null = trousers).
  final Color? robe;

  /// Sleeveless: arms are bare skin from the shoulder.
  final bool bareArms;

  /// Sunken sockets, open jaw with teeth, grey lips.
  final bool zombieFace;

  /// Exposed rib cage through a hole in the shirt.
  final bool ribs;
}

/// Per-frame posture. Angles are radians measured from straight down,
/// positive = toward the facing direction.
class HumanPose {
  /// Walk cycle phase and how much the legs move (0 = standing still).
  double walk = 0;
  double stride = 0;

  double frontArm = 0.15;
  double backArm = -0.15;
  double frontElbow = 0.35;
  double backElbow = 0.35;

  /// Torso tilt forward around the hips.
  double lean = 0;

  /// Head pushed forward (world units) and tilted (radians).
  double headForward = 0;
  double headTilt = 0;

  /// 0..1 mouth opening.
  double jaw = 0;

  /// Lower the whole body (crouch / slam landing), world units.
  double crouch = 0;

  /// Skip the default arms (the caller draws its own, e.g. a held weapon).
  bool drawArms = true;

  void reset() {
    walk = 0;
    stride = 0;
    frontArm = 0.15;
    backArm = -0.15;
    frontElbow = 0.35;
    backElbow = 0.35;
    lean = 0;
    headForward = 0;
    headTilt = 0;
    jaw = 0;
    crouch = 0;
    drawArms = true;
  }

  /// Natural arm swing opposite to the legs.
  void swingArms([double amount = 0.55]) {
    frontArm = -math.sin(walk) * amount * stride + 0.1;
    backArm = math.sin(walk) * amount * stride - 0.1;
  }
}

/// Positions of the main joints after posing, for attaching gear.
class HumanJoints {
  Offset frontShoulder = Offset.zero;
  Offset backShoulder = Offset.zero;
  Offset frontHand = Offset.zero;
  Offset backHand = Offset.zero;
  Offset frontHip = Offset.zero;
  Offset backHip = Offset.zero;
  Offset head = Offset.zero;
  Offset chest = Offset.zero;
  Offset belly = Offset.zero;
  double headRadius = 0;
  double shoulderWidth = 0;
  double torsoLength = 0;
  double upperArm = 0;
  double foreArm = 0;
  double armWidth = 0;
}

typedef HumanLayer = void Function(Canvas canvas, HumanJoints j);

/// Draws a standing figure in 3/4 view, facing +x, feet at the origin.
///
/// Every limb is a thick rounded stroke with a darker far side, which keeps
/// the figure readable at 40-60 px while still showing clothes and faces.
class Humanoid {
  Humanoid._();

  static final HumanJoints _j = HumanJoints();

  static Offset _dir(double a) => Offset(math.sin(a), math.cos(a));

  static HumanJoints paint(
    Canvas c,
    Ink ink,
    HumanLook l,
    HumanPose p, {
    HumanLayer? behind,
    HumanLayer? overTorso,
    HumanLayer? onHead,
    HumanLayer? front,
    bool shadow = true,
  }) {
    final h = l.height;
    final j = _j;
    final legLen = h * 0.44 * l.legScale;
    final thigh = legLen * 0.52, shin = legLen * 0.5;
    final torso = h * 0.32;
    final hr = h * 0.095 * l.headScale;
    final sw = h * 0.15 * l.bulk;
    final hw = h * 0.11 * l.bulk;

    // Bob up a little between steps.
    final bob = p.stride * h * 0.018 * (1 - math.cos(p.walk * 2)) * 0.5;
    final hipY = -legLen + p.crouch - bob;
    final hipC = Offset(0, hipY);

    // Torso tilted forward around the hip centre.
    final lean = p.lean;

    // Shoulder line rotates with the lean: positive lean moves it forward.
    final shoulderUp = torso;
    final sc = hipC + Offset(math.sin(lean) * shoulderUp, -math.cos(lean) * shoulderUp);
    j.frontShoulder = sc + Offset(sw * 0.42, 0);
    j.backShoulder = sc + Offset(-sw * 0.62, h * 0.004);
    j.frontHip = hipC + Offset(hw * 0.45, 0);
    j.backHip = hipC + Offset(-hw * 0.55, 0);
    j.chest = sc + Offset(math.sin(lean) * -torso * 0.25, torso * 0.28);
    j.belly = hipC + Offset(math.sin(lean) * torso * 0.3, -torso * 0.3);
    j.headRadius = hr;
    j.shoulderWidth = sw;
    j.torsoLength = torso;
    final neck = h * 0.035;
    j.head = sc + Offset(math.sin(lean) * (neck + hr) + p.headForward, -math.cos(lean) * (neck + hr));
    final upper = h * 0.18 * l.armScale, fore = h * 0.17 * l.armScale;
    j.upperArm = upper;
    j.foreArm = fore;
    final armW = h * 0.07 * l.armThick * (1 + math.max(0, l.bulk - 1) * 0.35);
    j.armWidth = armW;

    // Ground shadow.
    if (shadow) {
      c.drawOval(Rect.fromCenter(center: Offset(h * 0.03, 0), width: h * 0.42 * math.max(1, l.bulk * 0.85), height: h * 0.13),
          ink.f(const Color(0x66000000)));
    }

    // Default arm positions (also used by layers that attach to hands).
    final fe = j.frontShoulder + _dir(p.frontArm) * upper;
    j.frontHand = fe + _dir(p.frontArm + p.frontElbow) * fore;
    final be = j.backShoulder + _dir(p.backArm) * upper;
    j.backHand = be + _dir(p.backArm + p.backElbow) * fore;

    behind?.call(c, j);

    // ---- far side: arm, leg.
    if (p.drawArms) _arm(c, ink, l, j.backShoulder, be, j.backHand, armW, far: true);
    final legW = h * 0.085 * l.legThick * (1 + math.max(0, l.bulk - 1) * 0.3);
    final robe = l.robe;
    if (robe == null) {
      _leg(c, ink, l, j.backHip, p.walk + math.pi, p.stride, thigh, shin, legW, far: true);
      _leg(c, ink, l, j.frontHip, p.walk, p.stride, thigh, shin, legW, far: false);
    } else {
      // Feet peeking out under the robe.
      final step = math.sin(p.walk) * p.stride * h * 0.06;
      c.drawOval(Rect.fromCenter(center: Offset(-step - h * 0.02, -h * 0.015), width: h * 0.11, height: h * 0.05), ink.f(shade(l.shoes)));
      c.drawOval(Rect.fromCenter(center: Offset(step + h * 0.04, -h * 0.012), width: h * 0.12, height: h * 0.05), ink.f(l.shoes));
    }

    // ---- torso.
    _torso(c, ink, l, j, hipC, sc, sw, hw, torso);
    overTorso?.call(c, j);

    // ---- head.
    _head(c, ink, l, p, j, sc, neck, hr);
    onHead?.call(c, j);

    // ---- near arm.
    if (p.drawArms) _arm(c, ink, l, j.frontShoulder, fe, j.frontHand, armW, far: false);
    front?.call(c, j);
    return j;
  }

  /// Arm as sleeve + forearm + hand. Exposed for callers drawing custom arms.
  static void arm(Canvas c, Ink ink, HumanLook l, Offset shoulder, Offset hand, double upper, double fore, double width,
      {required bool far, bool bendDown = true}) {
    // Solve a simple two-bone chain so the hand reaches the target.
    final d = (hand - shoulder).distance.clamp(0.001, upper + fore - 0.01);
    final base = math.atan2(hand.dy - shoulder.dy, hand.dx - shoulder.dx);
    final cosA = ((upper * upper + d * d - fore * fore) / (2 * upper * d)).clamp(-1.0, 1.0);
    final a = math.acos(cosA) * (bendDown ? 1 : -1);
    final elbow = shoulder + Offset(math.cos(base + a), math.sin(base + a)) * upper;
    _arm(c, ink, l, shoulder, elbow, hand, width, far: far);
  }

  static void _arm(Canvas c, Ink ink, HumanLook l, Offset s, Offset e, Offset hnd, double w, {required bool far}) {
    final sleeve = l.bareArms ? l.skin : l.shirt;
    final k = far ? 0.3 : 0.0;
    c.drawLine(s, e, ink.s(shade(sleeve, 0.12 + k), w));
    c.drawLine(e, hnd, ink.s(shade(l.skin, 0.08 + k), w * 0.82));
    if (!far) {
      // Thin highlight along the top of the near arm.
      c.drawLine(s + Offset(0, -w * 0.18), e + Offset(0, -w * 0.18), ink.s(light(sleeve, 0.12), w * 0.25, 0.7));
    }
    c.drawCircle(hnd, w * 0.55, ink.f(shade(l.gloves ?? l.skin, 0.12 + k)));
  }

  static void _leg(Canvas c, Ink ink, HumanLook l, Offset hip, double phase, double stride, double thigh, double shin, double w,
      {required bool far}) {
    final amp = 0.45 * stride;
    final t = math.sin(phase) * amp;
    final swing = math.cos(phase);
    final bend = (swing > 0 ? swing : 0) * amp * 1.5 + 0.05;
    final knee = hip + _dir(t) * thigh;
    var foot = knee + _dir(t - bend) * shin;
    if (foot.dy > 0) foot = Offset(foot.dx, 0);
    final k = far ? 0.3 : 0.0;
    c.drawLine(hip, knee, ink.s(shade(l.pants, 0.05 + k), w));
    c.drawLine(knee, foot, ink.s(shade(l.pants, 0.15 + k), w * 0.85));
    // Boot pointing forward.
    final boot = Rect.fromLTWH(foot.dx - w * 0.45, foot.dy - w * 0.55, w * 1.35, w * 0.7);
    c.drawRRect(RRect.fromRectAndRadius(boot, Radius.circular(w * 0.3)), ink.f(shade(l.shoes, k)));
  }

  static void _torso(Canvas c, Ink ink, HumanLook l, HumanJoints j, Offset hipC, Offset sc, double sw, double hw,
      double torso) {
    final h = l.height;
    final robe = l.robe;
    final fs = j.frontShoulder, bs = j.backShoulder;
    final path = Path();
    if (robe != null) {
      // Gown flaring from the shoulders down to the ground.
      final hem = h * 0.02;
      path
        ..moveTo(bs.dx, bs.dy)
        ..quadraticBezierTo(sc.dx, sc.dy - h * 0.02, fs.dx, fs.dy)
        ..lineTo(fs.dx + sw * 0.5, hipC.dy + torso * 0.2)
        ..lineTo(sw * 1.25, -hem)
        ..lineTo(-sw * 1.35, -hem)
        ..lineTo(bs.dx - sw * 0.35, hipC.dy + torso * 0.1)
        ..close();
      c.drawPath(path, ink.f(robe));
      c.save();
      c.clipPath(path);
      c.drawRect(Rect.fromLTRB(-sw * 2, -h * 1.2, -sw * 0.3, 0), ink.f(shade(robe, 0.3)));
      // Hanging folds.
      for (var i = 0; i < 4; i++) {
        final x = -sw * 0.9 + i * sw * 0.6;
        c.drawLine(Offset(x, hipC.dy), Offset(x * 1.25, -hem), ink.s(shade(robe, 0.4), h * 0.012, 0.8));
      }
      // Ragged hem.
      final rag = Path()..moveTo(-sw * 1.4, -hem);
      for (var i = 0; i <= 10; i++) {
        final x = -sw * 1.4 + i * sw * 0.27;
        rag.lineTo(x, -hem - (i.isEven ? h * 0.05 : 0));
      }
      rag
        ..lineTo(sw * 1.3, 0)
        ..lineTo(-sw * 1.4, 0)
        ..close();
      c.drawPath(rag, ink.f(const Color(0xFF000000), 0.35));
      c.restore();
    } else {
      final bellyOut = l.belly * torso * 0.55;
      path
        ..moveTo(bs.dx, bs.dy)
        ..quadraticBezierTo(sc.dx, sc.dy - h * 0.025, fs.dx, fs.dy)
        // Chest down to the belly, pushed out when bloated.
        ..quadraticBezierTo(fs.dx + sw * 0.25 + bellyOut, (fs.dy + hipC.dy) / 2 + bellyOut * 0.3, j.frontHip.dx + hw * 0.25, hipC.dy + h * 0.015)
        ..lineTo(j.backHip.dx - hw * 0.2, hipC.dy + h * 0.015)
        ..quadraticBezierTo(bs.dx - sw * 0.15, (bs.dy + hipC.dy) / 2, bs.dx, bs.dy)
        ..close();
      c.drawPath(path, ink.f(l.shirt));
      c.save();
      c.clipPath(path);
      // Far half in shadow, belt line, light on the chest.
      c.drawRect(Rect.fromLTRB(-sw * 2, sc.dy - h * 0.2, bs.dx + sw * 0.55, hipC.dy + h * 0.05), ink.f(shade(l.shirt, 0.28)));
      c.drawOval(Rect.fromCenter(center: j.chest + Offset(sw * 0.25, -torso * 0.08), width: sw * 0.8, height: torso * 0.35),
          ink.f(light(l.shirt, 0.12), 0.6));
      if (l.ribs) {
        final hole = Rect.fromCenter(center: j.chest + Offset(sw * 0.1, torso * 0.12), width: sw * 0.9, height: torso * 0.5);
        c.drawOval(hole, ink.f(const Color(0xFF3A1210)));
        for (var i = 0; i < 4; i++) {
          final y = hole.top + hole.height * (0.2 + i * 0.2);
          c.drawLine(Offset(hole.left + hole.width * 0.15, y), Offset(hole.right - hole.width * 0.1, y + h * 0.008),
              ink.s(const Color(0xFFD8CBB0), h * 0.012));
        }
      }
      if (l.torn) {
        // Blood soaked into the cloth.
        c.drawOval(Rect.fromCenter(center: j.chest + Offset(sw * 0.35, torso * 0.35), width: sw * 0.55, height: torso * 0.4),
            ink.f(const Color(0xFF5E0F0C), 0.75));
        c.drawOval(Rect.fromCenter(center: j.belly + Offset(-sw * 0.25, 0), width: sw * 0.4, height: torso * 0.25),
            ink.f(const Color(0xFF4A0C0A), 0.6));
      }
      c.restore();
      if (l.torn) {
        // Ragged hem showing skin underneath.
        final y = hipC.dy + h * 0.015;
        final rag = Path()..moveTo(j.backHip.dx - hw * 0.2, y);
        final x0 = j.backHip.dx - hw * 0.2, x1 = j.frontHip.dx + hw * 0.25;
        for (var i = 1; i <= 6; i++) {
          final x = x0 + (x1 - x0) * i / 6;
          rag.lineTo(x - (x1 - x0) / 12, y + (i.isOdd ? h * 0.035 : h * 0.01));
          rag.lineTo(x, y);
        }
        c.drawPath(rag, ink.f(shade(l.shirt, 0.15)));
      }
      // Waist / belt.
      c.drawLine(Offset(j.backHip.dx - hw * 0.15, hipC.dy + h * 0.005), Offset(j.frontHip.dx + hw * 0.2, hipC.dy + h * 0.005),
          ink.s(shade(l.pants, 0.35), h * 0.025));
    }
    c.drawPath(path, ink.s(const Color(0xFF000000), h * 0.012, 0.35));
  }

  static void _head(Canvas c, Ink ink, HumanLook l, HumanPose p, HumanJoints j, Offset sc, double neck, double hr) {
    final h = l.height;
    final hc = j.head;
    // Neck.
    c.drawLine(sc + Offset(hr * 0.1, 0), hc + Offset(-hr * 0.05, hr * 0.6), ink.s(shade(l.skin, 0.2), hr * 0.8));
    c.save();
    c.translate(hc.dx, hc.dy);
    c.rotate(p.headTilt);
    final face = Rect.fromCenter(center: Offset.zero, width: hr * 1.9, height: hr * 2.1);
    c.drawOval(face, ink.f(l.skin));
    // Back of the head in shadow, cheek highlight.
    c.save();
    c.clipPath(Path()..addOval(face));
    c.drawRect(Rect.fromLTRB(-hr * 1.2, -hr * 1.2, -hr * 0.35, hr * 1.2), ink.f(shade(l.skin, 0.25)));
    c.drawCircle(Offset(hr * 0.45, -hr * 0.35), hr * 0.45, ink.f(light(l.skin, 0.15), 0.5));
    final hair = l.hair;
    if (hair != null) {
      final cap = Path()
        ..moveTo(-hr * 1.0, hr * 0.15)
        ..quadraticBezierTo(-hr * 1.1, -hr * 1.3, hr * 0.3, -hr * 1.1)
        ..quadraticBezierTo(hr * 0.9, -hr * 0.95, hr * 0.95, -hr * 0.4)
        ..lineTo(hr * 0.2, -hr * 0.55)
        ..lineTo(-hr * 0.2, -hr * 0.2)
        ..close();
      c.drawPath(cap, ink.f(hair));
    }
    c.restore();
    c.drawOval(face, ink.s(const Color(0xFF000000), h * 0.011, 0.35));

    // Ear.
    c.drawOval(Rect.fromCenter(center: Offset(-hr * 0.25, hr * 0.1), width: hr * 0.35, height: hr * 0.5), ink.f(shade(l.skin, 0.18)));

    // Eyes: the near one sits closer to the face edge.
    final eyeY = -hr * 0.05;
    final near = Offset(hr * 0.62, eyeY), far = Offset(hr * 0.15, eyeY);
    if (l.zombieFace) {
      c.drawOval(Rect.fromCenter(center: near, width: hr * 0.42, height: hr * 0.36), ink.f(const Color(0xFF1C1010)));
      c.drawOval(Rect.fromCenter(center: far, width: hr * 0.34, height: hr * 0.32), ink.f(const Color(0xFF1C1010)));
    }
    if (l.glowEyes) {
      c.drawCircle(near, hr * 0.28, ink.g(l.eye, 0.7));
      c.drawCircle(far, hr * 0.22, ink.g(l.eye, 0.6));
    }
    final pupil = l.zombieFace && !l.glowEyes ? const Color(0xFFCFC8A8) : l.eye;
    c.drawCircle(near, hr * 0.12, ink.f(pupil));
    c.drawCircle(far, hr * 0.1, ink.f(pupil));
    if (!l.zombieFace) {
      // Brow line.
      c.drawLine(far + Offset(-hr * 0.12, -hr * 0.2), near + Offset(hr * 0.12, -hr * 0.22), ink.s(shade(l.skin, 0.45), hr * 0.12));
    }
    // Nose.
    c.drawLine(Offset(hr * 0.78, eyeY + hr * 0.05), Offset(hr * 0.95, hr * 0.32), ink.s(shade(l.skin, 0.25), hr * 0.14));

    // Mouth: a line, or an open jaw with teeth.
    final open = p.jaw;
    if (l.zombieFace || open > 0.05) {
      final m = Rect.fromCenter(center: Offset(hr * 0.5, hr * 0.6 + open * hr * 0.12), width: hr * 0.7, height: hr * (0.18 + open * 0.45));
      c.drawOval(m, ink.f(const Color(0xFF2A0A08)));
      if (l.zombieFace) {
        for (var i = 0; i < 4; i++) {
          final x = m.left + m.width * (0.2 + i * 0.2);
          c.drawLine(Offset(x, m.top + m.height * 0.1), Offset(x, m.top + m.height * 0.45), ink.s(const Color(0xFFD9D0B4), hr * 0.07));
        }
      }
    } else {
      c.drawLine(Offset(hr * 0.3, hr * 0.62), Offset(hr * 0.78, hr * 0.58), ink.s(shade(l.skin, 0.5), hr * 0.08));
    }
    c.restore();
  }
}
