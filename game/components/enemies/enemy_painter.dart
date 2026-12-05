import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/view_config.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/math_utils.dart';
import '../../../models/enemy_model.dart';
import '../../render/humanoid.dart';
import '../../render/ink.dart';
import '../companion/dog_painter.dart';
import 'enemy.dart';

/// Body plan used to draw a kind. Hybrids reuse a parent's plan and add
/// the other parent's visual signature (sacs, bombs, horns, streaks).
enum _Plan { walker, runner, brute, spitter, exploder, crawler, caster, dog, screamer, reviver, riot, burrower }

/// Draws every zombie and hybrid standing in 3/4 view, facing +x, feet at
/// the origin. Looks are built once per enemy and cached on it.
class EnemyPainter {
  EnemyPainter._();

  static final Ink _ink = Ink();
  static final HumanPose _pose = HumanPose();

  static _Plan _plan(EnemyKind k) => switch (k) {
        EnemyKind.walker => _Plan.walker,
        EnemyKind.runner || EnemyKind.blastRunner || EnemyKind.shadowHunter => _Plan.runner,
        EnemyKind.brute || EnemyKind.ravager || EnemyKind.demolisher => _Plan.brute,
        EnemyKind.spitter => _Plan.spitter,
        EnemyKind.exploder => _Plan.exploder,
        EnemyKind.stalker || EnemyKind.venomStalker => _Plan.crawler,
        EnemyKind.necromorph || EnemyKind.plagueSummoner => _Plan.caster,
        EnemyKind.zombieDog => _Plan.dog,
        EnemyKind.screamer => _Plan.screamer,
        EnemyKind.reviver => _Plan.reviver,
        EnemyKind.riot => _Plan.riot,
        EnemyKind.burrower => _Plan.burrower,
      };

  /// Standing height of a kind in world units.
  static double heightOf(EnemyDef d) => d.radius *
      switch (_plan(d.kind)) {
        _Plan.crawler => 2.3,
        _Plan.dog => 3.3,
        _Plan.riot => 3.1,
        _Plan.caster => 3.4,
        _Plan.brute => 3.0,
        _Plan.exploder => 2.9,
        _ => ViewConfig.humanoidHeight,
      };

  static const _hair = [null, Color(0xFF2A2420), Color(0xFF4A3A2A), Color(0xFF6B6B66), null, Color(0xFF3A2A1A)];
  static const _shirts = [Color(0xFF3E4A5A), Color(0xFF5A5A52), Color(0xFF6B3A2E), Color(0xFF4F5638)];
  static const _pants = [Color(0xFF2F3440), Color(0xFF3A342C), Color(0xFF26262A)];

  static HumanLook _buildLook(Enemy e) {
    final d = e.def;
    final h = heightOf(d);
    final v = (e.seed * 7).floor();
    switch (_plan(d.kind)) {
      case _Plan.walker:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: v.isEven ? d.secondary : _shirts[v % _shirts.length],
          pants: _pants[v % _pants.length],
          hair: _hair[v % _hair.length],
          torn: true,
          zombieFace: true,
          ribs: v % 3 == 0,
        );
      case _Plan.runner:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: d.kind == EnemyKind.shadowHunter ? const Color(0xFF1C1A26) : d.secondary,
          pants: const Color(0xFF241A18),
          bulk: 0.82,
          armScale: 1.08,
          bareArms: true,
          torn: true,
          zombieFace: true,
          ribs: true,
          eye: d.kind == EnemyKind.shadowHunter ? d.secondary : const Color(0xFFE04A3A),
          glowEyes: true,
        );
      case _Plan.brute:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: d.kind == EnemyKind.demolisher ? const Color(0xFF3A2A20) : d.secondary,
          pants: const Color(0xFF231B26),
          bulk: 1.55,
          headScale: 0.72,
          armScale: 1.05,
          armThick: 1.5,
          legThick: 1.25,
          bareArms: true,
          torn: true,
          zombieFace: true,
          eye: Palette.amber,
          glowEyes: true,
        );
      case _Plan.spitter:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: const Color(0xFF4A4A40),
          pants: const Color(0xFF2A3220),
          bulk: 1.25,
          belly: 0.7,
          torn: true,
          zombieFace: true,
          eye: d.secondary,
          glowEyes: true,
        );
      case _Plan.exploder:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: shade(d.primary, 0.25),
          pants: const Color(0xFF3A3020),
          bulk: 1.5,
          belly: 1,
          headScale: 0.85,
          legScale: 0.85,
          bareArms: true,
          zombieFace: true,
        );
      case _Plan.crawler:
      case _Plan.dog:
        return HumanLook(height: h, skin: d.primary, shirt: d.primary, pants: d.primary);
      case _Plan.screamer:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: const Color(0xFF5A4A52),
          pants: const Color(0xFF2A2630),
          hair: const Color(0xFF2A2420),
          bulk: 0.8,
          armScale: 1.15,
          torn: true,
          zombieFace: true,
          eye: d.secondary,
          glowEyes: true,
        );
      case _Plan.reviver:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: const Color(0xFF4F5638),
          pants: d.secondary,
          shoes: const Color(0xFF1E1C18),
          torn: true,
          zombieFace: true,
          ribs: true,
          eye: const Color(0xFFE04A3A),
          glowEyes: e.revived,
        );
      case _Plan.riot:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: d.secondary,
          pants: const Color(0xFF16181C),
          shoes: const Color(0xFF0E0E10),
          gloves: const Color(0xFF111214),
          bulk: 1.2,
          zombieFace: true,
        );
      case _Plan.burrower:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: d.secondary,
          pants: const Color(0xFF3A2E20),
          bulk: 1.05,
          armScale: 1.15,
          torn: true,
          zombieFace: true,
          eye: const Color(0xFFD9A441),
          glowEyes: true,
        );
      case _Plan.caster:
        return HumanLook(
          height: h,
          skin: d.primary,
          shirt: shade(d.primary, 0.45),
          pants: const Color(0xFF1E2636),
          robe: shade(d.primary, 0.5),
          bulk: 0.9,
          armScale: 1.3,
          armThick: 0.75,
          zombieFace: true,
          eye: d.secondary,
          glowEyes: true,
        );
    }
  }

  static final DogFrame _dogFrame = DogFrame();
  static final Paint _bar = Paint();
  static final Paint _shimmer = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;

  static void paint(Canvas canvas, Enemy e) {
    final d = e.def;
    // The reviver's eyes start glowing once it has risen.
    if (d.revives && e.revived && !(e.look as HumanLook?)!.glowEyes) e.look = null;
    final look = (e.look ??= _buildLook(e)) as HumanLook;
    final h = look.height;
    final r = e.radius;
    var deathT = 0.0;
    if (e.dead) deathT = (e.deathTimer / e.deathDuration).clamp(0.0, 1.0);
    final alpha = e.visibility * e.spawnFade * (1 - deathT * 0.85);
    if (alpha <= 0.01) return;
    _ink.reset(alpha: alpha, flash: e.hitFlash);

    // Face left or right with a small dead zone.
    final cf = math.cos(e.facing);
    if (cf > 0.2) {
      e.faceDir = 1;
    } else if (cf < -0.2) {
      e.faceDir = -1;
    }

    // Stealth shimmer makes hidden stalkers barely perceptible.
    if (e.visibility < 0.9 && !e.dead) {
      canvas.drawOval(Rect.fromCenter(center: Offset(0, -h * 0.4), width: r * 2.6 * (1 + 0.06 * math.sin(e.animTime * 9)), height: h),
          _shimmer..color = d.secondary.withValues(alpha: 0.25 * (1 - e.visibility)));
    }

    if (e.underground) {
      // Only a moving mound of dirt shows.
      _mound(canvas, e);
      return;
    }
    canvas.save();
    // Rising out of the ground when spawning.
    if (e.spawnFade < 1) canvas.translate(0, (1 - e.spawnFade) * h * 0.2);
    canvas.scale(e.faceDir, 1);
    if (deathT > 0) canvas.rotate(-Curves.easeIn(math.min(1, deathT * 1.4)) * math.pi / 2);
    // Reviver lying down, then pushing itself back up.
    final fallen = math.max(e.downPose, e.risePose);
    if (fallen > 0) canvas.rotate(-Curves.easeOut(fallen) * math.pi / 2 * 0.95);
    if (e.buffed) {
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 2.6, height: r),
          _ink.g(const Color(0xFFC0392B), 0.45 + 0.2 * math.sin(e.animTime * 12)));
    }

    final p = _pose..reset();
    final speedFrac = (e.currentSpeed / math.max(1, e.speed)).clamp(0.0, 1.0);
    p
      ..walk = e.walkCycle
      ..stride = speedFrac;

    switch (_plan(d.kind)) {
      case _Plan.walker:
        _walker(canvas, e, look, p);
      case _Plan.runner:
        _runner(canvas, e, look, p);
      case _Plan.brute:
        _brute(canvas, e, look, p);
      case _Plan.spitter:
        _spitter(canvas, e, look, p);
      case _Plan.exploder:
        _exploder(canvas, e, look, p);
      case _Plan.crawler:
        _crawler(canvas, e, h, speedFrac);
      case _Plan.caster:
        _caster(canvas, e, look, p);
      case _Plan.dog:
        _dogFrame
          ..walk = e.walkCycle * 0.9
          ..stride = speedFrac
          ..bite = e.attackPose
          ..time = e.animTime;
        DogPainter.paint(canvas, _ink, _dogFrame, zombie: true, size: r / 11);
      case _Plan.screamer:
        _screamer(canvas, e, look, p);
      case _Plan.reviver:
        _reviver(canvas, e, look, p);
      case _Plan.riot:
        _riot(canvas, e, look, p);
      case _Plan.burrower:
        _burrower(canvas, e, look, p);
    }
    canvas.restore();

    if (e.dead) return;
    final mid = Offset(0, -h * 0.5);

    // Fuse warning flash.
    if (e.fuseProgress > 0) {
      final speed = 6 + e.fuseProgress * 26;
      final on = math.sin(e.animTime * speed) > 0;
      canvas.drawOval(Rect.fromCenter(center: mid, width: r * 2.6 * (1 + e.fuseProgress * 0.5), height: h * (1 + e.fuseProgress * 0.3)),
          _ink.g(on ? Palette.red : Palette.amber, 0.3 + 0.45 * e.fuseProgress));
    }
    // Summon cast circle on the ground.
    if (e.castGlow > 0) {
      final ring = Rect.fromCenter(center: Offset.zero, width: r * (3 + e.castGlow * 1.6), height: r * (1.4 + e.castGlow * 0.8));
      canvas.drawOval(ring, _ink.s(d.secondary, 2.5, 0.8 * e.castGlow));
      for (var i = 0; i < 6; i++) {
        final a = e.animTime * 3 + i * math.pi / 3;
        canvas.drawCircle(Offset(math.cos(a) * ring.width / 2, math.sin(a) * ring.height / 2), 2.5, _ink.f(d.secondary, e.castGlow));
      }
    }

    // Health bar above the head for damaged tougher enemies.
    if (e.health < e.maxHealth && e.visibility > 0.6 && (d.difficulty != DifficultyClass.basic || e.isHybrid)) {
      final w = math.max(24.0, r * 2);
      final y = -h - 10;
      canvas.drawRect(Rect.fromLTWH(-w / 2, y, w, 4), _bar..color = const Color(0xAA000000));
      canvas.drawRect(Rect.fromLTWH(-w / 2, y, w * e.healthFraction, 4), _bar..color = e.isHybrid ? Palette.blood : Palette.red);
    }
  }

  // ------------------------------------------------------------- plans

  static void _walker(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final t = e.animTime;
    final reach = e.attackPose;
    p
      ..stride = p.stride * 0.75
      ..lean = 0.18 + reach * 0.15
      ..frontArm = 1.25 + math.sin(t * 2.1 + e.seed) * 0.12 + reach * 0.3
      ..backArm = 1.05 - math.sin(t * 1.7) * 0.1 + reach * 0.2
      ..frontElbow = 0.12
      ..backElbow = 0.2
      ..headTilt = 0.22 + math.sin(t * 1.3 + e.seed) * 0.08
      ..headForward = l.height * 0.03
      ..jaw = 0.25 + reach * 0.6;
    Humanoid.paint(c, _ink, l, p, front: (c, j) => _wounds(c, j, l));
  }

  static void _runner(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final strike = e.attackPose;
    final d = e.def;
    p
      ..walk = e.walkCycle * 1.4
      ..stride = math.min(1, p.stride * 1.3)
      ..lean = 0.42 - strike * 0.1
      ..headForward = l.height * 0.06
      ..jaw = 0.5 + strike * 0.4;
    p.swingArms(1.1);
    if (strike > 0) {
      p
        ..frontArm = lerpDouble(p.frontArm, 1.55, strike)
        ..backArm = lerpDouble(p.backArm, 1.35, strike)
        ..frontElbow = 0.1;
    }
    Humanoid.paint(
      c,
      _ink,
      l,
      p,
      behind: d.kind == EnemyKind.shadowHunter ? (c, j) => _streaks(c, e, j, d.secondary) : null,
      overTorso: (c, j) {
        // Exposed muscle stripes.
        for (var i = 0; i < 3; i++) {
          final y = j.chest.dy + j.torsoLength * (0.05 + i * 0.18);
          c.drawLine(Offset(j.chest.dx - j.shoulderWidth * 0.3, y), Offset(j.chest.dx + j.shoulderWidth * 0.45, y + 1.5),
              _ink.s(const Color(0xFFD0705A), 1.3, 0.8));
        }
        if (d.kind == EnemyKind.blastRunner) _bombs(c, e, j, d.secondary, 3);
      },
    );
  }

  static void _brute(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final d = e.def;
    final raise = e.slamPose;
    final punch = e.attackPose;
    p
      ..walk = e.walkCycle * 0.75
      ..stride = p.stride * 0.8
      ..lean = 0.28 - raise * 0.3
      ..frontArm = lerpDouble(0.35 + punch * 1.15, math.pi - 0.35, raise)
      ..backArm = lerpDouble(0.15, math.pi - 0.15, raise)
      ..frontElbow = lerpDouble(0.25, -0.35, raise)
      ..backElbow = lerpDouble(0.3, -0.3, raise)
      ..crouch = raise > 0.95 ? l.height * 0.04 : 0
      ..jaw = 0.3 + raise * 0.5;
    Humanoid.paint(
      c,
      _ink,
      l,
      p,
      behind: d.kind == EnemyKind.demolisher ? (c, j) => _bombs(c, e, j, d.secondary, 2, onBack: true) : null,
      overTorso: (c, j) {
        // Scars and a torn harness.
        final w = j.shoulderWidth, t = j.torsoLength;
        c.drawLine(j.chest + Offset(-w * 0.3, -t * 0.1), j.chest + Offset(w * 0.2, t * 0.25), _ink.s(const Color(0xFFE0A0B0), 2, 0.6));
        c.drawLine(j.chest + Offset(-w * 0.1, t * 0.3), j.chest + Offset(w * 0.35, t * 0.45), _ink.s(const Color(0xFFE0A0B0), 2, 0.6));
        c.drawLine(j.frontShoulder, j.belly + Offset(-w * 0.4, 0), _ink.s(shade(l.shirt, 0.3), w * 0.25));
        if (d.kind == EnemyKind.ravager) {
          for (var i = 0; i < 3; i++) {
            final y = j.chest.dy + t * (0.0 + i * 0.2);
            c.drawLine(Offset(j.chest.dx - w * 0.2, y), Offset(j.chest.dx + w * 0.5, y + 2), _ink.s(d.secondary, 2, 0.9));
          }
        }
        if (d.kind == EnemyKind.demolisher) _bombs(c, e, j, d.secondary, 3);
      },
      onHead: d.kind == EnemyKind.ravager ? (c, j) => _horns(c, j) : null,
      front: (c, j) {
        // Huge fists.
        c.drawCircle(j.frontHand, j.armWidth * 0.62, _ink.f(l.skin));
        c.drawCircle(j.frontHand + Offset(j.armWidth * 0.2, -j.armWidth * 0.1), j.armWidth * 0.35, _ink.f(shade(l.skin, 0.3)));
      },
    );
  }

  static void _spitter(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final open = e.attackPose;
    final d = e.def;
    p
      ..stride = p.stride * 0.7
      ..lean = 0.32 + open * 0.1
      ..headForward = l.height * 0.04
      ..headTilt = -open * 0.35
      ..frontArm = 0.35
      ..backArm = 0.1
      ..jaw = 0.4 + open * 0.6;
    Humanoid.paint(
      c,
      _ink,
      l,
      p,
      behind: (c, j) => _sacs(c, e, j, d.secondary, 3),
      onHead: (c, j) {
        // Swollen glowing throat sac.
        final pulse = 1 + math.sin(e.animTime * 4) * 0.08 + open * 0.35;
        final s = j.head + Offset(j.headRadius * 0.3, j.headRadius * 1.15);
        c.drawOval(Rect.fromCenter(center: s, width: j.headRadius * 1.5 * pulse, height: j.headRadius * 1.1 * pulse), _ink.f(d.secondary, 0.9));
        c.drawCircle(s + Offset(j.headRadius * 0.2, -j.headRadius * 0.15), j.headRadius * 0.2, _ink.f(Palette.white, 0.45));
        if (open > 0.2) {
          c.drawCircle(j.head + Offset(j.headRadius * 0.9, j.headRadius * 0.6), j.headRadius * 0.4 * open, _ink.g(d.secondary, open));
        }
      },
    );
  }

  static void _exploder(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final f = e.fuseProgress;
    final pulse = 1 + math.sin(e.animTime * (5 + f * 25)) * (0.03 + f * 0.06);
    c.save();
    c.scale(pulse, 1 / pulse);
    p
      ..stride = p.stride * 0.6
      ..lean = -0.05
      ..frontArm = 0.55
      ..backArm = 0.45
      ..frontElbow = 0.4
      ..jaw = 0.2 + f * 0.6;
    Humanoid.paint(c, _ink, l, p, overTorso: (c, j) => _pustules(c, e, j, e.def.secondary, 6));
    c.restore();
  }

  static void _caster(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final d = e.def;
    final cast = e.castGlow;
    final idle = math.sin(e.animTime * 2);
    p
      ..stride = p.stride * 0.5
      ..lean = 0.08
      ..frontArm = lerpDouble(0.3 + idle * 0.05, 2.4, cast)
      ..backArm = lerpDouble(0.1, 2.2, cast)
      ..frontElbow = lerpDouble(0.6, -0.2, cast)
      ..backElbow = lerpDouble(0.6, -0.2, cast)
      ..headTilt = idle * 0.05
      ..jaw = 0.2 + cast * 0.5;
    Humanoid.paint(
      c,
      _ink,
      l,
      p,
      behind: (c, j) {
        // Bone spikes growing out of the back.
        for (var i = 0; i < 5; i++) {
          final base = Offset.lerp(j.backShoulder, j.backHip, 0.1 + i * 0.2)!;
          final len = l.height * (0.12 + (i.isEven ? 0.05 : 0)) * (1 + idle * 0.05);
          final a = -2.4 + i * 0.22;
          final tip = base + Offset(math.cos(a), math.sin(a)) * len;
          final n = Offset(-math.sin(a), math.cos(a)) * l.height * 0.018;
          c.drawPath(
              Path()
                ..moveTo(base.dx + n.dx, base.dy + n.dy)
                ..lineTo(tip.dx, tip.dy)
                ..lineTo(base.dx - n.dx, base.dy - n.dy)
                ..close(),
              _ink.f(light(d.primary, 0.3)));
        }
        if (d.kind == EnemyKind.plagueSummoner) _sacs(c, e, j, d.secondary, 4);
      },
      overTorso: (c, j) {
        // Glowing growths pulse faster while casting.
        final speed = 3 + cast * 12;
        for (var i = 0; i < 3; i++) {
          final pos = j.chest + Offset(j.shoulderWidth * (-0.2 + i * 0.3), j.torsoLength * (0.1 + (i % 2) * 0.3));
          final g = 0.6 + 0.4 * math.sin(e.animTime * speed + i);
          c.drawCircle(pos, l.height * 0.05, _ink.g(d.secondary, 0.7 * g));
          c.drawCircle(pos, l.height * 0.025, _ink.f(d.secondary, g));
        }
      },
      front: (c, j) {
        if (cast > 0.1) {
          c.drawCircle(j.frontHand, l.height * 0.06 * cast, _ink.g(d.secondary, cast));
          c.drawCircle(j.backHand, l.height * 0.05 * cast, _ink.g(d.secondary, cast * 0.8));
        }
      },
    );
  }

  /// Crawling infected on all fours: hunched back, head low and forward,
  /// jointed arms reaching ahead and bent legs pushing from behind.
  static void _crawler(Canvas c, Enemy e, double h, double speedFrac) {
    final d = e.def;
    final body = d.primary;
    final eye = d.kind == EnemyKind.venomStalker ? const Color(0xFFB45CFF) : d.secondary;
    final cyc = e.walkCycle * 1.3;
    final strike = e.attackPose;
    final len = h * 1.15;
    final bob = math.sin(cyc * 2) * h * 0.03 * speedFrac;
    final shoulder = Offset(len * 0.3 + strike * len * 0.1, -h * 0.62 + bob - strike * h * 0.1);
    final hip = Offset(-len * 0.32, -h * 0.55 - bob);
    final limbW = h * 0.12;
    c.drawOval(Rect.fromCenter(center: Offset(h * 0.05, 0), width: len * 1.45, height: h * 0.24), _ink.f(const Color(0x66000000)));

    // One arm (front) and one leg (back) per side; far side first.
    void limbs(bool far) {
      final ph = cyc + (far ? math.pi : 0);
      final col = far ? shade(body, 0.38) : body;
      // Arm: elbow sticks out sideways and up like a crawling corpse.
      final handX = shoulder.dx + len * (0.32 + strike * 0.3) + math.sin(ph) * len * 0.14 * speedFrac;
      final hand = Offset(handX, -math.max(0, math.cos(ph)) * h * 0.1 * speedFrac);
      final elbow = Offset((shoulder.dx + hand.dx) / 2 + len * 0.02, shoulder.dy - h * 0.12);
      c.drawLine(shoulder, elbow, _ink.s(col, limbW));
      c.drawLine(elbow, hand, _ink.s(shade(col, 0.1), limbW * 0.8));
      for (var k = -1; k <= 1; k++) {
        c.drawLine(hand, hand + Offset(h * 0.09, k * h * 0.03 + h * 0.02), _ink.s(const Color(0xFF2A2024), limbW * 0.25));
      }
      // Leg: thigh down, shin back to the toes.
      final footX = hip.dx - len * 0.18 - math.sin(ph) * len * 0.14 * speedFrac;
      final foot = Offset(footX, -math.max(0, -math.cos(ph)) * h * 0.08 * speedFrac);
      final knee = Offset(hip.dx + len * 0.12, -h * 0.2);
      c.drawLine(hip, knee, _ink.s(col, limbW * 1.1));
      c.drawLine(knee, foot, _ink.s(shade(col, 0.15), limbW * 0.85));
      c.drawLine(foot, foot + Offset(-h * 0.08, 0), _ink.s(shade(col, 0.3), limbW * 0.6));
    }

    limbs(true);
    // Arched torso from hips to shoulders with a ridge of vertebrae.
    final back = Path()
      ..moveTo(hip.dx - h * 0.08, hip.dy + h * 0.12)
      ..quadraticBezierTo(hip.dx - h * 0.02, hip.dy - h * 0.3, (hip.dx + shoulder.dx) / 2, math.min(hip.dy, shoulder.dy) - h * 0.28)
      ..quadraticBezierTo(shoulder.dx + h * 0.08, shoulder.dy - h * 0.25, shoulder.dx + h * 0.16, shoulder.dy + h * 0.02)
      ..quadraticBezierTo(shoulder.dx, shoulder.dy + h * 0.22, (hip.dx + shoulder.dx) / 2, hip.dy + h * 0.14)
      ..close();
    c.drawPath(back, _ink.f(body));
    c.save();
    c.clipPath(back);
    c.drawRect(Rect.fromLTRB(hip.dx - h, hip.dy + h * 0.02, shoulder.dx + h, 0), _ink.f(shade(body, 0.35)));
    // Ribs showing through stretched skin.
    for (var k = 0; k < 4; k++) {
      final x = hip.dx + (shoulder.dx - hip.dx) * (0.35 + k * 0.13);
      c.drawLine(Offset(x, hip.dy - h * 0.12), Offset(x + h * 0.04, hip.dy + h * 0.08), _ink.s(light(body, 0.25), h * 0.025, 0.7));
    }
    c.restore();
    for (var k = 0; k < 6; k++) {
      final t = 0.15 + k * 0.13;
      final x = hip.dx + (shoulder.dx - hip.dx) * t;
      final y = math.min(hip.dy, shoulder.dy) - h * (0.2 + math.sin(t * math.pi) * 0.08);
      c.drawCircle(Offset(x, y), h * 0.035, _ink.f(light(body, 0.3)));
    }
    if (d.kind == EnemyKind.venomStalker) {
      for (var k = 0; k < 3; k++) {
        final x = hip.dx + (shoulder.dx - hip.dx) * (0.3 + k * 0.2);
        final pos = Offset(x, math.min(hip.dy, shoulder.dy) - h * 0.27);
        c.drawCircle(pos, h * (0.09 + 0.012 * math.sin(e.animTime * 3 + k)), _ink.f(d.secondary, 0.9));
        c.drawCircle(pos + Offset(-h * 0.025, -h * 0.025), h * 0.028, _ink.f(Palette.white, 0.5));
      }
    }
    c.drawPath(back, _ink.s(const Color(0xFF000000), 1, 0.35));
    // Head hanging low in front of the shoulders, jaw open.
    final hr = h * 0.17;
    final head = shoulder + Offset(h * 0.22, h * 0.05);
    c.drawOval(Rect.fromCenter(center: head, width: hr * 2.1, height: hr * 1.9), _ink.f(body));
    c.drawRect(Rect.fromLTRB(head.dx - hr, head.dy - hr, head.dx - hr * 0.3, head.dy + hr), _ink.f(shade(body, 0.3), 0.6));
    c.drawOval(Rect.fromCenter(center: head + Offset(hr * 0.45, hr * 0.6), width: hr * 1.1, height: hr * (0.35 + strike * 0.55)),
        _ink.f(const Color(0xFF200A0A)));
    for (var k = 0; k < 3; k++) {
      final x = head.dx + hr * (0.1 + k * 0.28);
      c.drawLine(Offset(x, head.dy + hr * 0.45), Offset(x, head.dy + hr * 0.65), _ink.s(const Color(0xFFD9D0B4), hr * 0.1));
    }
    for (final o in [Offset(hr * 0.55, -hr * 0.2), Offset(hr * 0.05, -hr * 0.25)]) {
      c.drawCircle(head + o, hr * 0.3, _ink.g(eye, 0.8));
      c.drawCircle(head + o, hr * 0.14, _ink.f(eye));
    }
    limbs(false);
  }

  static void _screamer(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final s = e.castGlow;
    p
      ..stride = p.stride * 0.7
      ..lean = lerpDouble(0.1, -0.25, s)
      ..frontArm = lerpDouble(0.3, 1.9, s)
      ..backArm = lerpDouble(0.2, 1.7, s)
      ..frontElbow = 0.2
      ..headTilt = -s * 0.5
      ..jaw = 0.4 + s * 0.6;
    Humanoid.paint(c, _ink, l, p, onHead: (c, j) {
      // Stretched, unhinged jaw.
      final hr = j.headRadius;
      c.drawOval(Rect.fromCenter(center: j.head + Offset(hr * 0.5, hr * (0.9 + s * 0.3)), width: hr * 0.9, height: hr * (0.6 + s * 0.9)),
          _ink.f(const Color(0xFF200808)));
      if (s > 0.2) {
        for (var i = 1; i <= 3; i++) {
          final rr = hr * (1.2 + i * 0.9 * s);
          c.drawArc(Rect.fromCircle(center: j.head + Offset(hr * 0.6, hr * 0.6), radius: rr), -0.7, 1.4, false,
              _ink.s(e.def.secondary, 2, 0.6 * s / i));
        }
      }
    });
  }

  static void _reviver(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final rage = e.revived;
    p
      ..walk = e.walkCycle * (rage ? 1.4 : 1)
      ..stride = math.min(1, p.stride * (rage ? 1.3 : 0.75))
      ..lean = rage ? 0.4 : 0.15
      ..frontArm = rage ? 1.4 + e.attackPose * 0.2 : 1.15 + e.attackPose * 0.3
      ..backArm = rage ? 1.2 : 1.0
      ..frontElbow = 0.15
      ..headForward = l.height * (rage ? 0.06 : 0.02)
      ..jaw = rage ? 0.8 : 0.3;
    if (!rage) p.swingArms(0.2);
    Humanoid.paint(c, _ink, l, p, overTorso: (c, j) {
      // Bandages wrapped round the chest and a dog tag.
      for (var i = 0; i < 3; i++) {
        final y = j.chest.dy + j.torsoLength * (0.1 + i * 0.22);
        c.drawLine(Offset(j.chest.dx - j.shoulderWidth * 0.5, y), Offset(j.chest.dx + j.shoulderWidth * 0.55, y + 3),
            _ink.s(const Color(0xFFBDB6A0), 2.4, 0.85));
      }
      if (rage) {
        // Steam rising off the enraged body.
        for (var i = 0; i < 3; i++) {
          final t = (e.animTime * 1.5 + i * 0.33) % 1.0;
          c.drawCircle(j.head + Offset(-j.headRadius * (0.5 - i * 0.4), -j.headRadius * (1 + t * 3)), j.headRadius * 0.4 * (1 - t),
              _ink.f(const Color(0xFFC0392B), 0.35 * (1 - t)));
        }
      }
    });
  }

  static void _riot(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    p
      ..stride = p.stride * 0.75
      ..lean = 0.12
      ..frontArm = 0.9 + e.attackPose * 0.5
      ..frontElbow = 0.9
      ..backArm = 0.4 + e.attackPose * 0.6
      ..jaw = 0.3;
    Humanoid.paint(
      c,
      _ink,
      l,
      p,
      overTorso: (c, j) {
        final plate = Rect.fromCenter(center: j.chest + Offset(j.shoulderWidth * 0.1, j.torsoLength * 0.2), width: j.shoulderWidth * 1.3, height: j.torsoLength * 0.7);
        c.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(j.shoulderWidth * 0.2)), _ink.f(const Color(0xFF2A2D33)));
        c.drawRect(Rect.fromCenter(center: plate.center + Offset(0, -j.torsoLength * 0.1), width: plate.width * 0.6, height: j.torsoLength * 0.1),
            _ink.f(const Color(0xFFD8D4C8), 0.75));
      },
      onHead: (c, j) {
        final hr = j.headRadius;
        final dome = Rect.fromCenter(center: j.head + Offset(-hr * 0.05, -hr * 0.3), width: hr * 2.3, height: hr * 1.9);
        c.drawArc(dome, math.pi, math.pi, true, _ink.f(const Color(0xFF1C1E24)));
        // Cracked visor.
        final visor = Rect.fromLTWH(j.head.dx - hr * 0.1, j.head.dy - hr * 0.5, hr * 1.25, hr * 1.2);
        c.drawRRect(RRect.fromRectAndRadius(visor, Radius.circular(hr * 0.3)), _ink.f(const Color(0xFF9AB4C0), 0.3));
        c.drawLine(visor.topLeft + Offset(hr * 0.3, hr * 0.1), visor.bottomRight - Offset(hr * 0.4, hr * 0.2), _ink.s(const Color(0xFFE8ECEE), 0.8, 0.7));
      },
      front: (c, j) {
        // Riot shield held out in front.
        final h = l.height;
        final sr = Rect.fromCenter(center: j.frontHand + Offset(h * 0.06, -h * 0.02), width: h * 0.12, height: h * 0.62);
        final rr = RRect.fromRectAndRadius(sr, Radius.circular(h * 0.03));
        c.drawRRect(rr, _ink.f(const Color(0xFF8AA0AE), 0.55));
        c.drawRRect(rr, _ink.s(const Color(0xFF2A2D33), 2.5));
        c.drawRect(Rect.fromCenter(center: sr.center + Offset(0, -h * 0.12), width: sr.width * 0.75, height: h * 0.05), _ink.f(const Color(0xFFE8E4DA), 0.6));
      },
    );
  }

  static void _burrower(Canvas c, Enemy e, HumanLook l, HumanPose p) {
    final strike = e.attackPose;
    p
      ..lean = 0.35
      ..frontArm = 1.0 + strike * 0.6
      ..backArm = 0.8 + strike * 0.4
      ..frontElbow = 0.6
      ..backElbow = 0.6
      ..headForward = l.height * 0.04
      ..jaw = 0.5;
    Humanoid.paint(c, _ink, l, p, overTorso: (c, j) {
      // Clumps of soil stuck to the body.
      for (var i = 0; i < 5; i++) {
        final pos = j.chest + Offset(j.shoulderWidth * (-0.5 + (i % 3) * 0.45), j.torsoLength * (0.1 + (i ~/ 3) * 0.45));
        c.drawCircle(pos, j.shoulderWidth * 0.16, _ink.f(const Color(0xFF4A3A28), 0.85));
      }
    }, front: (c, j) {
      // Long digging claws.
      for (var k = -1; k <= 1; k++) {
        c.drawLine(j.frontHand, j.frontHand + Offset(j.armWidth * 1.4, k * j.armWidth * 0.5 + j.armWidth * 0.4),
            _ink.s(const Color(0xFF2A2018), j.armWidth * 0.3));
      }
    });
  }

  /// Underground burrower: a churning hump of dirt.
  static void _mound(Canvas c, Enemy e) {
    final r = e.radius;
    final wob = math.sin(e.animTime * 14) * 2;
    c.drawOval(Rect.fromCenter(center: const Offset(0, 1), width: r * 2.6, height: r * 1.1), _ink.f(const Color(0x55000000)));
    c.drawOval(Rect.fromCenter(center: Offset(0, -r * 0.25 + wob * 0.3), width: r * 2.2, height: r * 1.1), _ink.f(const Color(0xFF5A4A34)));
    c.drawOval(Rect.fromCenter(center: Offset(-r * 0.2, -r * 0.45 + wob * 0.3), width: r * 1.2, height: r * 0.55), _ink.f(const Color(0xFF7A6A52)));
    for (var i = 0; i < 4; i++) {
      final a = e.animTime * 6 + i * 1.6;
      c.drawCircle(Offset(math.cos(a) * r * 0.9, -r * 0.3 + math.sin(a * 1.3) * r * 0.25), r * 0.14, _ink.f(const Color(0xFF4A3A28)));
    }
  }

  // --------------------------------------------------------- decorations

  static void _wounds(Canvas c, HumanJoints j, HumanLook l) {
    c.drawCircle(j.frontHand, j.armWidth * 0.3, _ink.f(const Color(0xFF5E0F0C), 0.8));
  }

  static void _horns(Canvas c, HumanJoints j) {
    final hr = j.headRadius;
    for (final o in [Offset(hr * 0.1, -hr * 0.6), Offset(-hr * 0.5, -hr * 0.5)]) {
      final base = j.head + o;
      c.drawPath(
          Path()
            ..moveTo(base.dx - hr * 0.25, base.dy)
            ..quadraticBezierTo(base.dx + hr * 0.2, base.dy - hr * 1.6, base.dx + hr * 1.0, base.dy - hr * 1.5)
            ..quadraticBezierTo(base.dx + hr * 0.3, base.dy - hr * 0.8, base.dx + hr * 0.3, base.dy)
            ..close(),
          _ink.f(const Color(0xFFE8D0B0)));
    }
  }

  static void _bombs(Canvas c, Enemy e, HumanJoints j, Color col, int n, {bool onBack = false}) {
    final f = e.fuseProgress;
    for (var i = 0; i < n; i++) {
      final g = 0.55 + 0.45 * math.sin(e.animTime * (4 + f * 20) + i * 1.3);
      final base = onBack ? j.backShoulder : j.chest;
      final pos = base + Offset(j.shoulderWidth * (onBack ? -0.3 : -0.35 + i * 0.35), j.torsoLength * (onBack ? 0.3 + i * 0.3 : 0.35));
      final rr = j.shoulderWidth * 0.28;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: pos, width: rr * 1.4, height: rr * 2.1), Radius.circular(rr * 0.4)),
          _ink.f(const Color(0xFF6E3A22)));
      c.drawCircle(pos + Offset(0, -rr * 1.1), rr * 0.45, _ink.g(col, 0.5 * g + f * 0.4));
      c.drawCircle(pos + Offset(0, -rr * 1.1), rr * 0.25, _ink.f(light(col, 0.3 * g)));
    }
  }

  static void _pustules(Canvas c, Enemy e, HumanJoints j, Color col, int n) {
    final f = e.fuseProgress;
    for (var i = 0; i < n; i++) {
      final g = 0.55 + 0.45 * math.sin(e.animTime * (4 + f * 20) + i * 1.3);
      final pos = j.belly + Offset(j.shoulderWidth * (-0.5 + (i % 3) * 0.45), -j.torsoLength * (0.1 + (i ~/ 3) * 0.4));
      final rr = j.shoulderWidth * (0.16 + (i % 2) * 0.06);
      c.drawCircle(pos, rr * 1.6, _ink.g(col, 0.5 * g + f * 0.4));
      c.drawCircle(pos, rr, _ink.f(light(col, 0.3 * g)));
    }
  }

  static void _sacs(Canvas c, Enemy e, HumanJoints j, Color col, int n) {
    for (var i = 0; i < n; i++) {
      final g = 1 + 0.12 * math.sin(e.animTime * 3 + i * 2);
      final pos = Offset.lerp(j.backShoulder, j.backHip, 0.15 + i * 0.25)! + Offset(-j.shoulderWidth * 0.35, 0);
      final rr = j.shoulderWidth * 0.32 * g;
      c.drawCircle(pos, rr, _ink.f(col, 0.9));
      c.drawCircle(pos + Offset(-rr * 0.3, -rr * 0.3), rr * 0.3, _ink.f(Palette.white, 0.45));
    }
  }

  static void _streaks(Canvas c, Enemy e, HumanJoints j, Color col) {
    if (e.currentSpeed < 60) return;
    for (var i = 0; i < 3; i++) {
      final y = j.chest.dy + j.torsoLength * (i * 0.4 - 0.1);
      c.drawLine(Offset(-j.shoulderWidth * 1.2, y), Offset(-j.shoulderWidth * 3, y + 2), _ink.s(col, 2, 0.45));
    }
  }
}
