import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/cosmetics_config.dart';
import '../../../core/config/view_config.dart';
import '../../../core/theme/palette.dart';
import '../../../models/melee_model.dart';
import '../../../models/weapon_model.dart';
import '../../render/humanoid.dart';
import '../../render/ink.dart';

/// Everything that changes from frame to frame when drawing the survivor.
class SurvivorFrame {
  double walk = 0;
  double stride = 0;

  /// Aim direction on screen, already mirrored into the facing side
  /// (-pi/2 = straight up, 0 = forward, pi/2 = straight down).
  double aim = 0;

  /// 0..1 recoil kick.
  double kick = 0;
  double hurt = 0;
  double alpha = 1;
  double time = 0;

  /// Carried melee weapon and its strike: [meleeSwing] runs 1 -> 0 during a
  /// strike, [meleeAim] is the strike direction in the same frame as [aim]
  /// (may point behind), [meleeHold] keeps a continuous weapon raised.
  MeleeId? melee;
  double meleeSwing = 0;
  double meleeAim = 0;
  bool meleeHold = false;

  bool get striking => melee != null && (meleeSwing > 0 || meleeHold);
}

/// The full outfit to draw.
class SurvivorGear {
  const SurvivorGear({required this.skin, required this.finish, required this.headgear, required this.back, this.armband});

  /// Class armband colour (null = none).
  final Color? armband;
  final SkinDef skin;
  final FinishDef finish;
  final HeadgearDef headgear;
  final BackDef back;

  static final SurvivorGear standard = SurvivorGear(
    skin: CosmeticsConfig.skins.first,
    finish: CosmeticsConfig.finishes.first,
    headgear: CosmeticsConfig.headgear.first,
    back: CosmeticsConfig.backs.first,
  );
}

/// Draws the survivor standing, in 3/4 view, facing +x with the feet at the
/// origin. Shared by the in-game player and the locker preview.
class SurvivorPainter {
  SurvivorPainter._();

  static final Ink _ink = Ink()..flashColor = const Color(0xFFB03028);
  static final HumanPose _pose = HumanPose();

  /// Standing height of the survivor in world units.
  static const double height = 18 * ViewConfig.humanoidHeight;

  static final Map<String, HumanLook> _looks = {};

  static HumanLook _look(SkinDef s, bool bareHead) {
    final zombie = s.style == OutfitStyle.zombie;
    return HumanLook(
      height: height,
      skin: s.skinTone ?? Palette.skin,
      shirt: s.uniform,
      pants: s.uniformDark,
      shoes: s.boots,
      gloves: zombie ? null : s.gloves,
      hair: bareHead || zombie ? const Color(0xFF2A2420) : null,
      eye: const Color(0xFF221A14),
      bulk: s.style == OutfitStyle.riot ? 1.15 : 1.05,
      torn: zombie,
      zombieFace: zombie,
    );
  }

  static void paint(
    Canvas c,
    SurvivorFrame f, {
    required SurvivorGear gear,
    GunStyle style = GunStyle.standard,
    double gunLength = 20,
    double gunWidth = 6,
    Color gunAccent = Palette.accent,
  }) {
    final skin = gear.skin;
    final hazmat = skin.style == OutfitStyle.hazmat;
    final bareHead = !hazmat && gear.headgear.style == HeadgearStyle.none;
    final look = _looks.putIfAbsent('${skin.id}/$bareHead', () => _look(skin, bareHead));
    _ink.reset(alpha: f.alpha, flash: f.hurt);
    final p = _pose
      ..reset()
      ..walk = f.walk
      ..stride = f.stride
      ..lean = 0.05 + f.stride * 0.05
      ..drawArms = false;

    final aim = f.aim.clamp(-1.45, 1.45);
    final dir = Offset(math.cos(aim), math.sin(aim));
    final norm = Offset(-dir.dy, dir.dx);
    final gl = gunLength * 1.25;
    final kick = f.kick * 3;
    var pivot = Offset.zero;
    Offset along(double a, double n) => pivot + dir * (a - kick) + norm * n;
    final striking = f.striking;

    Humanoid.paint(
      c,
      _ink,
      look,
      p,
      behind: (c, j) {
        pivot = Offset.lerp(j.frontShoulder, j.backShoulder, 0.35)! + Offset(0, j.torsoLength * 0.3);
        _back(c, j, gear.back);
        if (style == GunStyle.flamethrower) _fuelTank(c, j, gear.finish);
        final melee = f.melee;
        if (melee != null && !striking) _holstered(c, j, melee, f.time);
        if (!striking) {
          // Support hand on the foregrip.
          Humanoid.arm(c, _ink, look, j.backShoulder, along(gl * 0.62, gunWidth * 0.4), j.upperArm, j.foreArm, j.armWidth, far: true);
        }
      },
      overTorso: (c, j) => _outfit(c, j, skin, f.time),
      onHead: (c, j) => hazmat ? _hazmatHood(c, j, skin) : _headgear(c, j, gear.headgear, skin),
      front: (c, j) {
        _gun(c, style, pivot, dir, gl, gunWidth, kick, gear.finish, gunAccent, f.time);
        Humanoid.arm(c, _ink, look, j.frontShoulder, along(gl * 0.16, gunWidth * 0.7), j.upperArm, j.foreArm, j.armWidth, far: false);
        final band = gear.armband;
        if (band != null && !striking) {
          final hand = along(gl * 0.16, gunWidth * 0.7);
          final a = Offset.lerp(j.frontShoulder, hand, 0.16)!;
          final b = Offset.lerp(j.frontShoulder, hand, 0.27)!;
          c.drawLine(a, b, _ink.s(band, j.armWidth * 1.2));
        }
        if (striking) _strike(c, j, look, f);
      },
    );
  }

  // ------------------------------------------------------------ outfits

  static void _outfit(Canvas c, HumanJoints j, SkinDef s, double time) {
    switch (s.style) {
      case OutfitStyle.soldier:
        _vest(c, j, s);
      case OutfitStyle.zombie:
        // Bite wound on the shoulder and dirt on the shirt.
        c.drawCircle(j.frontShoulder + Offset(-j.shoulderWidth * 0.2, j.torsoLength * 0.12), j.shoulderWidth * 0.18,
            _ink.f(const Color(0xFF5E0F0C), 0.85));
        c.drawLine(j.chest + Offset(-j.shoulderWidth * 0.4, j.torsoLength * 0.4), j.chest + Offset(j.shoulderWidth * 0.1, j.torsoLength * 0.55),
            _ink.s(const Color(0xFF2A1E18), 1.5, 0.6));
      case OutfitStyle.hazmat:
        // Zip, taped seams and a chest badge.
        final top = Offset.lerp(j.backShoulder, j.frontShoulder, 0.6)!;
        c.drawLine(top + Offset(0, j.torsoLength * 0.1), Offset(top.dx, j.belly.dy + j.torsoLength * 0.25), _ink.s(const Color(0xFF6E5A14), 1.4));
        c.drawLine(j.backShoulder + Offset(0, j.torsoLength * 0.6), j.frontShoulder + Offset(0, j.torsoLength * 0.6),
            _ink.s(const Color(0xFF1E1E1E), j.torsoLength * 0.08, 0.8));
        c.drawRect(Rect.fromCenter(center: j.chest + Offset(j.shoulderWidth * 0.35, -j.torsoLength * 0.02), width: 5, height: 4),
            _ink.f(const Color(0xFF1E1E1E)));
      case OutfitStyle.riot:
        final w = j.shoulderWidth, t = j.torsoLength;
        final plate = Rect.fromCenter(center: j.chest + Offset(w * 0.1, t * 0.2), width: w * 1.35, height: t * 0.75);
        c.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(w * 0.25)), _ink.f(s.vest));
        c.drawRect(Rect.fromLTWH(plate.left, plate.top, plate.width * 0.3, plate.height), _ink.f(shade(s.vest, 0.35)));
        c.drawLine(plate.topCenter + Offset(w * 0.15, 4), plate.bottomCenter + Offset(w * 0.15, -4), _ink.s(light(s.vest, 0.15), 1.2));
        c.drawRect(Rect.fromCenter(center: plate.center + Offset(w * 0.2, -t * 0.12), width: w * 0.5, height: t * 0.1),
            _ink.f(const Color(0xFFD8D4C8), 0.8));
        // Heavy shoulder guards.
        for (final sh in [j.backShoulder, j.frontShoulder]) {
          final r = Rect.fromCenter(center: sh + Offset(0, -j.armWidth * 0.1), width: w * 0.9, height: w * 0.62);
          c.drawOval(r, _ink.f(sh == j.backShoulder ? shade(s.vest, 0.3) : s.vest));
          c.drawOval(r, _ink.s(const Color(0xFF000000), 0.8, 0.5));
        }
      case OutfitStyle.ghillie:
        // Strips of cloth and leaves hanging off the shoulders and back.
        final rnd = math.Random(5);
        const tones = [Color(0xFF3A4226), Color(0xFF55603A), Color(0xFF6B5E3A), Color(0xFF2E3420)];
        for (var i = 0; i < 16; i++) {
          final start = Offset.lerp(j.backShoulder, j.frontShoulder, rnd.nextDouble())! + Offset(0, rnd.nextDouble() * j.torsoLength * 0.8);
          final len = j.torsoLength * (0.25 + rnd.nextDouble() * 0.3);
          final sway = math.sin(time * 3 + i) * 1.5;
          c.drawLine(start, start + Offset(sway - 1, len), _ink.s(tones[i % tones.length], 2.2));
        }
    }
  }

  static void _vest(Canvas c, HumanJoints j, SkinDef s) {
    final w = j.shoulderWidth, t = j.torsoLength;
    final top = Offset.lerp(j.backShoulder, j.frontShoulder, 0.5)!;
    final r = Rect.fromLTWH(top.dx - w * 0.75, top.dy + t * 0.12, w * 1.45, t * 0.72);
    final rr = RRect.fromRectAndRadius(r, Radius.circular(w * 0.18));
    c.drawRRect(rr, _ink.f(s.vest));
    c.drawRect(Rect.fromLTWH(r.left, r.top, r.width * 0.32, r.height), _ink.f(shade(s.vest, 0.3)));
    for (var i = 0; i < 3; i++) {
      final pr = Rect.fromLTWH(r.left + r.width * (0.38 + i * 0.2), r.top + r.height * 0.52, r.width * 0.17, r.height * 0.36);
      c.drawRRect(RRect.fromRectAndRadius(pr, const Radius.circular(1.5)), _ink.f(s.pouch));
      c.drawLine(pr.topLeft + Offset(0, pr.height * 0.3), pr.topRight + Offset(0, pr.height * 0.3), _ink.s(shade(s.pouch, 0.35), 0.8));
    }
    c.drawLine(j.frontShoulder + Offset(-w * 0.15, 0), Offset(r.left + r.width * 0.62, r.top + 1), _ink.s(shade(s.vest, 0.2), w * 0.22));
    final trim = s.trim;
    if (trim != null) {
      c.drawRect(Rect.fromLTWH(r.left + r.width * 0.42, r.top + r.height * 0.08, r.width * 0.42, r.height * 0.13), _ink.f(trim));
    }
    c.drawRRect(rr, _ink.s(const Color(0xFF000000), 0.8, 0.4));
  }

  static void _hazmatHood(Canvas c, HumanJoints j, SkinDef s) {
    final hr = j.headRadius;
    final hc = j.head;
    final hood = Rect.fromCenter(center: hc + Offset(-hr * 0.1, -hr * 0.05), width: hr * 2.5, height: hr * 2.6);
    c.drawOval(hood, _ink.f(s.uniform));
    c.drawRect(Rect.fromLTRB(hood.left, hood.top, hood.left + hood.width * 0.3, hood.bottom), _ink.f(shade(s.uniform, 0.25), 0.7));
    // Visor and filter.
    final visor = Rect.fromCenter(center: hc + Offset(hr * 0.45, -hr * 0.15), width: hr * 1.3, height: hr * 1.0);
    c.drawRRect(RRect.fromRectAndRadius(visor, Radius.circular(hr * 0.3)), _ink.f(const Color(0xFF6E8A96), 0.85));
    c.drawLine(visor.topLeft + Offset(hr * 0.2, hr * 0.15), visor.topLeft + Offset(hr * 0.6, hr * 0.15), _ink.s(Palette.white, 1, 0.6));
    c.drawCircle(hc + Offset(hr * 0.75, hr * 0.65), hr * 0.32, _ink.f(const Color(0xFF1E1E1E)));
    c.drawOval(hood, _ink.s(const Color(0xFF000000), 0.8, 0.4));
  }

  // ----------------------------------------------------------- headgear

  static void _headgear(Canvas c, HumanJoints j, HeadgearDef h, SkinDef s) {
    final hr = j.headRadius;
    final hc = j.head;
    switch (h.style) {
      case HeadgearStyle.none:
        break;
      case HeadgearStyle.helmet:
        _helmetDome(c, hc, hr, s.helmet, s.helmetLight);
        c.drawLine(hc + Offset(-hr * 0.55, -hr * 0.05), hc + Offset(-hr * 0.35, hr * 0.85), _ink.s(const Color(0xFF1E1C18), hr * 0.1, 0.7));
      case HeadgearStyle.riot:
        _helmetDome(c, hc, hr, h.color, light(h.color, 0.15));
        // Clear visor over the face.
        final visor = Path()
          ..moveTo(hc.dx - hr * 0.1, hc.dy - hr * 0.45)
          ..lineTo(hc.dx + hr * 1.15, hc.dy - hr * 0.45)
          ..quadraticBezierTo(hc.dx + hr * 1.3, hc.dy + hr * 0.4, hc.dx + hr * 0.6, hc.dy + hr * 0.95)
          ..lineTo(hc.dx - hr * 0.1, hc.dy + hr * 0.95)
          ..close();
        c.drawPath(visor, _ink.f(const Color(0xFF9AB4C0), 0.35));
        c.drawPath(visor, _ink.s(const Color(0xFF6E8A96), 1, 0.8));
      case HeadgearStyle.cap:
        final crown = Rect.fromCenter(center: hc + Offset(-hr * 0.05, -hr * 0.45), width: hr * 2.05, height: hr * 1.3);
        c.drawArc(crown, math.pi, math.pi, true, _ink.f(h.color));
        c.drawArc(crown, math.pi, math.pi * 0.35, true, _ink.f(shade(h.color, 0.3)));
        // Brim forward.
        c.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(hc.dx + hr * 0.3, crown.center.dy - hr * 0.08, hr * 1.2, hr * 0.26), Radius.circular(hr * 0.12)),
            _ink.f(shade(h.color, 0.15)));
        c.drawCircle(Offset(crown.center.dx, crown.top + 1), hr * 0.12, _ink.f(shade(h.color, 0.3)));
      case HeadgearStyle.beanie:
        final dome = Rect.fromCenter(center: hc + Offset(-hr * 0.05, -hr * 0.4), width: hr * 2.1, height: hr * 1.7);
        c.drawArc(dome, math.pi, math.pi, true, _ink.f(h.color));
        c.drawArc(dome, math.pi, math.pi * 0.35, true, _ink.f(shade(h.color, 0.3)));
        c.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(dome.left - 1, dome.center.dy - hr * 0.2, dome.width + 2, hr * 0.4), Radius.circular(hr * 0.15)),
            _ink.f(shade(h.color, 0.15)));
        for (var i = 0; i < 5; i++) {
          final x = dome.left + dome.width * (0.15 + i * 0.18);
          c.drawLine(Offset(x, dome.center.dy - hr * 0.15), Offset(x, dome.center.dy + hr * 0.15), _ink.s(shade(h.color, 0.35), 0.8));
        }
      case HeadgearStyle.bandana:
        // Cloth over nose and mouth, knot at the back.
        final cloth = Path()
          ..moveTo(hc.dx - hr * 0.3, hc.dy + hr * 0.05)
          ..lineTo(hc.dx + hr * 1.0, hc.dy + hr * 0.1)
          ..lineTo(hc.dx + hr * 0.75, hc.dy + hr * 1.0)
          ..lineTo(hc.dx + hr * 0.2, hc.dy + hr * 1.25)
          ..lineTo(hc.dx - hr * 0.3, hc.dy + hr * 0.8)
          ..close();
        c.drawPath(cloth, _ink.f(h.color));
        c.drawLine(hc + Offset(hr * 0.1, hr * 0.5), hc + Offset(hr * 0.8, hr * 0.45), _ink.s(shade(h.color, 0.3), 0.8));
        c.drawLine(hc + Offset(-hr * 0.85, hr * 0.15), hc + Offset(-hr * 1.3, hr * 0.6), _ink.s(h.color, hr * 0.22));
        c.drawLine(hc + Offset(-hr * 0.85, hr * 0.15), hc + Offset(-hr * 1.15, hr * 0.85), _ink.s(shade(h.color, 0.2), hr * 0.2));
      case HeadgearStyle.crown:
        // Ring of growths with glowing tips.
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + (i - 2) * 0.42;
          final base = hc + Offset(math.cos(a) * hr * 0.8, math.sin(a) * hr * 0.8 - hr * 0.1);
          final tip = base + Offset(math.cos(a), math.sin(a)) * hr * (0.9 + (i == 2 ? 0.4 : 0));
          final n = Offset(-math.sin(a), math.cos(a)) * hr * 0.16;
          c.drawPath(
              Path()
                ..moveTo(base.dx + n.dx, base.dy + n.dy)
                ..lineTo(tip.dx, tip.dy)
                ..lineTo(base.dx - n.dx, base.dy - n.dy)
                ..close(),
              _ink.f(const Color(0xFF4A5A30)));
          c.drawCircle(tip, hr * 0.26, _ink.g(h.color, 0.8));
          c.drawCircle(tip, hr * 0.13, _ink.f(light(h.color, 0.3)));
        }
        c.drawArc(Rect.fromCenter(center: hc + Offset(0, -hr * 0.35), width: hr * 2.1, height: hr * 1.2), math.pi, math.pi, false,
            _ink.s(const Color(0xFF3A4A26), hr * 0.25));
      case HeadgearStyle.titanHelm:
        final helm = Rect.fromCenter(center: hc + Offset(0, -hr * 0.1), width: hr * 2.4, height: hr * 2.45);
        c.drawRRect(RRect.fromRectAndRadius(helm, Radius.circular(hr * 0.7)), _ink.f(const Color(0xFF5E5A54)));
        c.drawRect(Rect.fromLTWH(helm.left, helm.top, helm.width * 0.35, helm.height), _ink.f(const Color(0xFF3E3A36), 0.8));
        final slit = Rect.fromLTWH(helm.left + helm.width * 0.35, helm.top + helm.height * 0.42, helm.width * 0.6, hr * 0.26);
        c.drawRect(slit.inflate(2), _ink.g(h.color, 0.8));
        c.drawRect(slit, _ink.f(light(h.color, 0.3)));
        c.drawRRect(RRect.fromRectAndRadius(helm, Radius.circular(hr * 0.7)), _ink.s(const Color(0xFF000000), 0.8, 0.4));
      case HeadgearStyle.hood:
        final hood = Path()
          ..moveTo(hc.dx - hr * 1.3, hc.dy + hr * 1.3)
          ..quadraticBezierTo(hc.dx - hr * 1.5, hc.dy - hr * 1.8, hc.dx + hr * 0.6, hc.dy - hr * 1.5)
          ..quadraticBezierTo(hc.dx + hr * 1.4, hc.dy - hr * 0.8, hc.dx + hr * 1.2, hc.dy + hr * 1.2)
          ..close();
        c.drawPath(hood, _ink.f(const Color(0xFF18203A)));
        c.drawOval(Rect.fromCenter(center: hc + Offset(hr * 0.35, hr * 0.15), width: hr * 1.3, height: hr * 1.6), _ink.f(const Color(0xFF06080E)));
        for (final o in [Offset(hr * 0.6, 0), Offset(hr * 0.15, 0)]) {
          c.drawCircle(hc + o, hr * 0.22, _ink.g(h.color, 0.8));
          c.drawCircle(hc + o, hr * 0.1, _ink.f(light(h.color, 0.4)));
        }
      case HeadgearStyle.gasMask:
        final mask = Rect.fromCenter(center: hc + Offset(hr * 0.35, hr * 0.1), width: hr * 1.6, height: hr * 1.8);
        c.drawRRect(RRect.fromRectAndRadius(mask, Radius.circular(hr * 0.6)), _ink.f(h.color));
        for (final o in [Offset(hr * 0.1, -hr * 0.2), Offset(hr * 0.65, -hr * 0.2)]) {
          c.drawCircle(hc + o, hr * 0.27, _ink.f(const Color(0xFF6E8A96), 0.9));
          c.drawCircle(hc + o, hr * 0.27, _ink.s(const Color(0xFF111111), 1));
        }
        // Filter canister and head strap.
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: hc + Offset(hr * 0.75, hr * 0.85), width: hr * 0.75, height: hr * 0.6),
            Radius.circular(hr * 0.2)), _ink.f(const Color(0xFF55585C)));
        c.drawLine(hc + Offset(-hr * 0.4, -hr * 0.45), hc + Offset(-hr * 0.9, hr * 0.1), _ink.s(const Color(0xFF151515), hr * 0.15));
    }
  }

  static void _helmetDome(Canvas c, Offset hc, double hr, Color col, Color lite) {
    final dome = Rect.fromCenter(center: hc + Offset(-hr * 0.08, -hr * 0.35), width: hr * 2.25, height: hr * 1.75);
    final rimY = dome.center.dy + hr * 0.12;
    final path = Path()
      ..addArc(dome, math.pi, math.pi)
      ..lineTo(dome.right + hr * 0.12, rimY)
      ..lineTo(dome.left - hr * 0.05, rimY)
      ..close();
    c.drawPath(path, _ink.f(col));
    c.save();
    c.clipPath(path);
    c.drawRect(Rect.fromLTRB(dome.left - 2, dome.top - 2, dome.left + dome.width * 0.3, dome.bottom), _ink.f(shade(col, 0.3)));
    c.drawOval(Rect.fromCenter(center: dome.center + Offset(hr * 0.25, -hr * 0.35), width: hr * 0.9, height: hr * 0.45), _ink.f(lite, 0.8));
    c.restore();
    c.drawLine(Offset(dome.left - hr * 0.05, rimY), Offset(dome.right + hr * 0.12, rimY), _ink.s(shade(col, 0.4), hr * 0.18));
    c.drawPath(path, _ink.s(const Color(0xFF000000), 0.8, 0.4));
  }

  // --------------------------------------------------------- back items

  static void _back(Canvas c, HumanJoints j, BackDef b) {
    final w = j.shoulderWidth, t = j.torsoLength;
    final anchor = j.backShoulder + Offset(-w * 0.35, t * 0.05);
    switch (b.style) {
      case BackStyle.none:
        break;
      case BackStyle.backpack:
        final r = Rect.fromLTWH(anchor.dx - w * 0.55, anchor.dy, w * 0.8, t * 0.85);
        c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(w * 0.2)), _ink.f(b.color));
        c.drawRect(Rect.fromLTWH(r.left, r.top + r.height * 0.55, r.width, r.height * 0.3), _ink.f(shade(b.color, 0.2)));
        // Rolled mat on top.
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left - 2, r.top - t * 0.16, r.width + 4, t * 0.18), Radius.circular(t * 0.09)),
            _ink.f(const Color(0xFF6B5A3A)));
        c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(w * 0.2)), _ink.s(const Color(0xFF000000), 0.8, 0.4));
      case BackStyle.radio:
        final r = Rect.fromLTWH(anchor.dx - w * 0.5, anchor.dy + t * 0.05, w * 0.7, t * 0.7);
        c.drawRect(r, _ink.f(b.color));
        c.drawRect(Rect.fromLTWH(r.left + 2, r.top + 3, r.width * 0.5, r.height * 0.25), _ink.f(const Color(0xFF1E201A)));
        c.drawCircle(Offset(r.right - 4, r.top + 5), 1.8, _ink.f(const Color(0xFFB8322A)));
        // Whip antenna.
        c.drawLine(Offset(r.left + 3, r.top), Offset(r.left - w * 0.3, r.top - t * 1.1), _ink.s(const Color(0xFF151515), 1));
      case BackStyle.spine:
        for (var i = 0; i < 5; i++) {
          final base = Offset.lerp(j.backShoulder, j.backHip, 0.05 + i * 0.2)! + Offset(-w * 0.3, 0);
          final a = -2.5 + i * 0.18;
          final len = t * (0.45 + (i.isEven ? 0.15 : 0));
          final tip = base + Offset(math.cos(a), math.sin(a)) * len;
          final n = Offset(-math.sin(a), math.cos(a)) * t * 0.06;
          c.drawPath(
              Path()
                ..moveTo(base.dx + n.dx, base.dy + n.dy)
                ..lineTo(tip.dx, tip.dy)
                ..lineTo(base.dx - n.dx, base.dy - n.dy)
                ..close(),
              _ink.f(b.color));
        }
        c.drawLine(j.backShoulder + Offset(-w * 0.3, 0), j.backHip + Offset(-w * 0.3, 0), _ink.s(shade(b.color, 0.3), w * 0.18));
      case BackStyle.halo:
        final center = j.head + Offset(-w * 0.2, t * 0.15);
        final ring = Rect.fromCenter(center: center, width: t * 1.5, height: t * 1.15);
        c.drawOval(ring, _ink.s(b.color, 3, 0.45));
        c.drawOval(ring.deflate(3), _ink.s(light(b.color, 0.35), 1.2, 0.8));
        c.drawOval(ring, _ink.g(b.color, 0.25));
      case BackStyle.medic:
        final r = Rect.fromLTWH(anchor.dx - w * 0.55, anchor.dy + t * 0.05, w * 0.78, t * 0.7);
        c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(w * 0.15)), _ink.f(b.color));
        final cc = r.center + Offset(-w * 0.05, 0);
        c.drawRect(Rect.fromCenter(center: cc, width: w * 0.14, height: t * 0.32), _ink.f(const Color(0xFFB02A22)));
        c.drawRect(Rect.fromCenter(center: cc, width: w * 0.4, height: t * 0.11), _ink.f(const Color(0xFFB02A22)));
    }
  }

  static void _fuelTank(Canvas c, HumanJoints j, FinishDef finish) {
    final w = j.shoulderWidth, t = j.torsoLength;
    final r = Rect.fromLTWH(j.backShoulder.dx - w * 0.75, j.backShoulder.dy + t * 0.05, w * 0.6, t * 0.85);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(w * 0.28)), _ink.f(finish.dark));
    c.drawRect(Rect.fromLTWH(r.left, r.top + r.height * 0.4, r.width, r.height * 0.14), _ink.f(const Color(0xFF8E2A1E)));
    c.drawLine(r.topLeft + Offset(r.width * 0.3, 2), r.bottomLeft + Offset(r.width * 0.3, -2), _ink.s(finish.highlight, 1.2));
  }

  // -------------------------------------------------------------- melee

  /// Melee weapon resting at the back hip while not striking.
  static void _holstered(Canvas c, HumanJoints j, MeleeId m, double time) {
    final hip = j.backHip + Offset(-j.shoulderWidth * 0.2, -j.torsoLength * 0.05);
    c.save();
    if (m == MeleeId.chainsaw) {
      // Slung across the back, bar pointing up.
      c.translate(j.backShoulder.dx - j.shoulderWidth * 0.35, j.backHip.dy - j.torsoLength * 0.1);
      c.rotate(-1.75);
    } else {
      // Tucked through the belt, pointing down behind the leg.
      c.translate(hip.dx, hip.dy - j.torsoLength * 0.15);
      c.rotate(m == MeleeId.knife ? 1.5 : 1.85);
    }
    c.scale(0.68);
    meleeShape(c, _ink, m, height, time, running: false);
    c.restore();
  }

  /// Far arm swinging (or holding out) the melee weapon.
  static void _strike(Canvas c, HumanJoints j, HumanLook look, SurvivorFrame f) {
    final m = f.melee!;
    double ang;
    var reach = (j.upperArm + j.foreArm) * 0.9;
    if (f.meleeHold) {
      ang = f.meleeAim + math.sin(f.time * 40) * 0.05;
    } else if (m == MeleeId.knife) {
      // Quick stab out and back.
      ang = f.meleeAim;
      reach *= 0.55 + 0.45 * math.sin((1 - f.meleeSwing) * math.pi);
    } else {
      // Chop from raised behind the shoulder down through the target.
      ang = f.meleeAim - 1.9 + (1 - f.meleeSwing) * 2.6;
    }
    final shoulder = j.backShoulder;
    final hand = shoulder + Offset(math.cos(ang), math.sin(ang)) * reach;
    Humanoid.arm(c, _ink, look, shoulder, hand, j.upperArm, j.foreArm, j.armWidth, far: false, bendDown: math.cos(ang) > 0);
    c.save();
    c.translate(hand.dx, hand.dy);
    c.rotate(ang);
    meleeShape(c, _ink, m, height, f.time, running: f.meleeHold);
    c.restore();
    if (!f.meleeHold && m != MeleeId.knife && f.meleeSwing > 0.1 && f.meleeSwing < 0.85) {
      final r = Rect.fromCircle(center: shoulder, radius: reach + height * 0.35);
      c.drawArc(r, ang - 1.0, 1.0, false, _ink.s(const Color(0xFFE8E4DA), 3, 0.4 * f.meleeSwing));
    }
  }

  /// Draws a melee weapon along +x starting at the grip (origin).
  static void meleeShape(Canvas c, Ink ink, MeleeId m, double h, double time, {required bool running}) {
    switch (m) {
      case MeleeId.knife:
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -1.8, 7, 3.6), const Radius.circular(1.5)), ink.f(const Color(0xFF1E1C1A)));
        final blade = Path()
          ..moveTo(4, -1.8)
          ..lineTo(4 + h * 0.15, -0.6)
          ..lineTo(4 + h * 0.17, 0.4)
          ..lineTo(4, 1.6)
          ..close();
        c.drawPath(blade, ink.f(const Color(0xFFB9BDC0)));
        c.drawLine(const Offset(5, -1.2), Offset(4 + h * 0.13, -0.5), ink.s(const Color(0xFFE8ECEE), 0.7));
      case MeleeId.machete:
        final len = h * 0.4;
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -2.2, 9, 4.4), const Radius.circular(2)), ink.f(const Color(0xFF3A2A1C)));
        final blade = Path()
          ..moveTo(6, -2.5)
          ..lineTo(6 + len, -3.5)
          ..quadraticBezierTo(6 + len + 6, 0, 6 + len, 3.5)
          ..lineTo(6, 2.5)
          ..close();
        c.drawPath(blade, ink.f(const Color(0xFFA8AAAC)));
        c.drawLine(const Offset(8, -2.4), Offset(4 + len, -3.1), ink.s(const Color(0x66FFFFFF), 1.2));
      case MeleeId.bat:
        final len = h * 0.44;
        final bat = Path()
          ..moveTo(-3, -1.6)
          ..lineTo(len * 0.45, -2.2)
          ..quadraticBezierTo(len, -4.2, len, 0)
          ..quadraticBezierTo(len, 4.2, len * 0.45, 2.2)
          ..lineTo(-3, 1.6)
          ..close();
        c.drawPath(bat, ink.f(const Color(0xFF9A7A4E)));
        c.drawLine(Offset(len * 0.4, -1.2), Offset(len * 0.95, -2.2), ink.s(const Color(0x55FFFFFF), 1));
        c.drawRect(const Rect.fromLTWH(-3, -1.8, 9, 3.6), ink.f(const Color(0xFF1E1C1A)));
        // Nails driven through the end.
        for (var i = 0; i < 3; i++) {
          final x = len * (0.72 + i * 0.09);
          c.drawLine(Offset(x, -3.2), Offset(x + 1, -6), ink.s(const Color(0xFF8A8F92), 0.9));
        }
      case MeleeId.axe:
        final len = h * 0.42;
        c.drawLine(const Offset(-3, 0), Offset(len, 0), ink.s(const Color(0xFF6B4A2E), 3.4));
        final head = Path()
          ..moveTo(len - 6, -2)
          ..lineTo(len + 1, -2)
          ..lineTo(len + 3, -9)
          ..quadraticBezierTo(len + 8, -3, len + 5, 4)
          ..lineTo(len + 1, 2)
          ..lineTo(len - 6, 2)
          ..close();
        c.drawPath(head, ink.f(const Color(0xFFB8322A)));
        c.drawLine(Offset(len + 3, -8), Offset(len + 5.5, 3), ink.s(const Color(0xFFD8DCDE), 1.4));
        c.drawRect(Rect.fromLTWH(len - 9, -2.5, 3, 5), ink.f(const Color(0xFF2A2A2A)));
      case MeleeId.chainsaw:
        final body = h * 0.17, bar = h * 0.32;
        final jitter = running ? math.sin(time * 60) * 0.6 : 0.0;
        c.translate(0, jitter);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-4, -4.5, body, 9), const Radius.circular(2.5)), ink.f(const Color(0xFFD9A441)));
        c.drawRect(Rect.fromLTWH(-4, -1, body * 0.5, 4), ink.f(const Color(0xFF2A2A2A)));
        // Guide bar with a moving chain.
        final bx = body - 5;
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx, -2.6, bar, 5.2), const Radius.circular(2.6)), ink.f(const Color(0xFF8A8F92)));
        final shift = running ? (time * 120) % 4 : 0.0;
        for (double x = bx + shift; x < bx + bar - 2; x += 4) {
          c.drawLine(Offset(x, -3.2), Offset(x + 1.5, -2.4), ink.s(const Color(0xFF3A3A3A), 1));
          c.drawLine(Offset(x, 3.2), Offset(x + 1.5, 2.4), ink.s(const Color(0xFF3A3A3A), 1));
        }
        if (running) c.drawCircle(Offset(-6, -3), 2, ink.f(const Color(0xFF5A5A5A), 0.5));
    }
  }

  // ---------------------------------------------------------------- guns

  static void _gun(Canvas c, GunStyle style, Offset pivot, Offset dir, double gl, double w, double kick, FinishDef fin, Color accent,
      double time) {
    c.save();
    c.translate(pivot.dx - dir.dx * kick, pivot.dy - dir.dy * kick);
    c.rotate(math.atan2(dir.dy, dir.dx));
    switch (style) {
      case GunStyle.standard:
        // Stock, receiver, magazine, barrel.
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-gl * 0.18, -w * 0.3, gl * 0.26, w * 0.75), const Radius.circular(1.5)),
            _ink.f(shade(fin.metal, 0.2)));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, -w * 0.45, gl * 0.62, w), const Radius.circular(1.5)), _ink.f(fin.metal));
        c.drawRect(Rect.fromLTWH(gl * 0.25, w * 0.5, w * 0.7, w * 0.95), _ink.f(fin.dark));
        c.drawRect(Rect.fromLTWH(gl * 0.6, -w * 0.18, gl * 0.42, w * 0.4), _ink.f(fin.dark));
        c.drawRect(Rect.fromLTWH(gl * 0.04, -w * 0.4, gl * 0.5, w * 0.18), _ink.f(fin.highlight));
        c.drawRect(Rect.fromLTWH(gl * 0.12, -w * 0.1, 2.5, w * 0.35), _ink.f(accent, 0.9));
      case GunStyle.sniper:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-gl * 0.22, -w * 0.25, gl * 0.3, w * 0.8), const Radius.circular(1.5)),
            _ink.f(shade(fin.metal, 0.25)));
        c.drawRect(Rect.fromLTWH(0, -w * 0.35, gl * 0.5, w * 0.8), _ink.f(fin.metal));
        c.drawRect(Rect.fromLTWH(gl * 0.48, -w * 0.14, gl * 0.6, w * 0.3), _ink.f(fin.dark));
        c.drawRect(Rect.fromLTWH(gl * 1.05, -w * 0.25, 3.5, w * 0.5), _ink.f(fin.dark));
        // Scope with a lens glint.
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(gl * 0.1, -w * 1.05, gl * 0.36, w * 0.55), const Radius.circular(2)),
            _ink.f(const Color(0xFF15161A)));
        c.drawCircle(Offset(gl * 0.46, -w * 0.78), w * 0.22, _ink.f(accent, 0.9));
        c.drawRect(Rect.fromLTWH(gl * 0.02, -w * 0.3, gl * 0.42, w * 0.15), _ink.f(fin.highlight));
      case GunStyle.crossbow:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-gl * 0.15, -w * 0.25, gl * 0.95, w * 0.55), const Radius.circular(1.5)),
            _ink.f(const Color(0xFF4A3826)));
        final tip = gl * 0.72;
        final limb = _ink.s(fin.metal, 2.6);
        c.drawLine(Offset(tip, 0), Offset(tip - gl * 0.14, -w * 1.9), limb);
        c.drawLine(Offset(tip, 0), Offset(tip - gl * 0.14, w * 1.9), limb);
        final pull = gl * 0.18 + kick * 3;
        final string = _ink.s(const Color(0xFFD8D0C0), 0.8, 0.9);
        c.drawLine(Offset(tip - gl * 0.14, -w * 1.9), Offset(pull, 0), string);
        c.drawLine(Offset(tip - gl * 0.14, w * 1.9), Offset(pull, 0), string);
        c.drawLine(Offset(pull, 0), Offset(tip + 5, 0), _ink.s(accent, 1.6));
      case GunStyle.flamethrower:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-gl * 0.1, -w * 0.45, gl * 0.75, w), const Radius.circular(2)), _ink.f(fin.metal));
        c.drawRect(Rect.fromLTWH(gl * 0.62, -w * 0.32, gl * 0.32, w * 0.64), _ink.f(fin.dark));
        c.drawRect(Rect.fromLTWH(gl * 0.2, w * 0.5, w * 0.6, w * 0.7), _ink.f(fin.dark));
        // Pilot light flickers at the nozzle.
        final flick = 0.6 + 0.4 * math.sin(time * 23);
        c.drawCircle(Offset(gl * 0.97, 0), 2.2 + flick, _ink.g(const Color(0xFFE8862E), 0.8));
        c.drawCircle(Offset(gl * 0.97, 0), 1.5, _ink.f(const Color(0xFFF6D46A)));
        c.drawRect(Rect.fromLTWH(0, -w * 0.4, gl * 0.4, w * 0.16), _ink.f(fin.highlight));
    }
    c.restore();
  }

}
