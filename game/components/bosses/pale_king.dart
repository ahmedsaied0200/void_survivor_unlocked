import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/boss_config.dart';
import '../../../core/config/elite_config.dart';
import '../../../core/config/game_config.dart';
import '../../../core/config/view_config.dart';
import '../../../models/boss_model.dart';
import '../../../models/enemy_model.dart';
import '../../render/humanoid.dart';
import '../../render/ink.dart';
import 'boss.dart';
import 'boss_painters.dart';

/// SECRET BOSS — the Pale King. Only shows up for players who stay
/// untouched for a long kill streak. Bone lances, blink strikes, a crown
/// nova and a guard of elites.
class PaleKing extends Boss {
  PaleKing({required super.cycle, required super.position, super.random}) : super(def: BossConfig.of(BossType.paleKing));

  double _cast = 0;
  double _strafe = 1;

  @override
  List<BossMove> buildMoves() => [
        BossMove('Bone Lances', _lances, weightByPhase: [3, 2, 1.5]),
        BossMove('Blink Strike', _blink, weightByPhase: [1.5, 2, 2]),
        BossMove('Crown Nova', _nova, minPhase: 2, weightByPhase: [0, 2, 2]),
        BossMove('Royal Guard', _guard, minPhase: 3, weightByPhase: [0, 0, 1.4]),
      ];

  @override
  double idleTimeForPhase(int phase) => switch (phase) { 1 => 1.4, 2 => 1.1, _ => 0.85 };

  @override
  void idleMovement(double dt) {
    if (rnd.nextDouble() < dt * 0.3) _strafe = -_strafe;
    kitePlayer(270, 1, strafe: _strafe);
    _cast = math.max(0, _cast - dt * 2);
    visibility += (1 - visibility) * math.min(1, dt * 8);
  }

  Iterable<double> _channel(double seconds) sync* {
    var t = 0.0;
    while (t < seconds) {
      t += dt;
      _cast = math.min(1, t / seconds);
      yield 0;
    }
  }

  /// A fan of bone lances at the player.
  Iterable<double> _lances() sync* {
    rooted = true;
    final volleys = phase >= 2 ? 3 : 2;
    for (var v = 0; v < volleys; v++) {
      yield* _channel(scaledWindup(0.45));
      final a = angleToPlayer();
      final n = 5 + phase * 2 + cycle;
      const spread = 0.9;
      for (var i = 0; i < n; i++) {
        final ang = a - spread / 2 + spread * i / (n - 1);
        game.combat.fireOrb(
          x: position.x + math.cos(ang) * radius,
          y: position.y + math.sin(ang) * radius,
          angle: ang,
          speed: 330 * speedScale,
          damage: contactDamage * 0.45,
          radius: 8,
          color: def.accent,
        );
      }
      game.audio.bossAttack();
      yield 0.35;
    }
    rooted = false;
  }

  /// Vanishes and strikes from beside the player.
  Iterable<double> _blink() sync* {
    rooted = true;
    var t = 0.0;
    while (t < 0.25) {
      t += dt;
      visibility = 1 - t / 0.25;
      yield 0;
    }
    final p = game.player;
    final side = p.aimAngle + (rnd.nextBool() ? 1 : -1) * math.pi / 2;
    position.setValues(
      (p.position.x + math.cos(side) * 90).clamp(radius, WorldConfig.width - radius),
      (p.position.y + math.sin(side) * 90).clamp(radius, WorldConfig.height - radius),
    );
    facing = angleToPlayer();
    final w = scaledWindup(0.6);
    final x = position.x + math.cos(facing) * 40, y = position.y + math.sin(facing) * 40;
    telegraphCircle(x, y, 90, w, color: def.accent);
    t = 0;
    while (t < w) {
      t += dt;
      visibility = (t / w).clamp(0.0, 1.0);
      _cast = visibility;
      yield 0;
    }
    visibility = 1;
    game.audio.bossAttack();
    game.effects.impact(x, y - ViewConfig.bodyLift, facing, def.accent);
    hitCircle(x, y, 90, contactDamage * 1.15);
    makeVulnerable(BossTuning.vulnerabilityWindow, BossTuning.vulnerableDamageBonus);
    yield BossTuning.vulnerabilityWindow;
    rooted = false;
  }

  /// Ring of lances in every direction, after a long tell.
  Iterable<double> _nova() sync* {
    rooted = true;
    final w = scaledWindup(1.0);
    telegraphCircle(position.x, position.y, 140, w, color: def.accent);
    yield* _channel(w);
    final n = 16 + cycle * 4;
    final off = rnd.nextDouble() * math.pi;
    for (var ring = 0; ring < (phase >= 3 ? 2 : 1); ring++) {
      for (var i = 0; i < n; i++) {
        final ang = off + ring * math.pi / n + i * math.pi * 2 / n;
        game.combat.fireOrb(x: position.x, y: position.y, angle: ang, speed: 260 * speedScale, damage: contactDamage * 0.4, color: def.accent);
      }
      game.cameraRig.shake(0.3);
      game.audio.bossAttack();
      yield 0.4;
    }
    makeVulnerable(BossTuning.vulnerabilityWindow, BossTuning.vulnerableDamageBonus);
    yield BossTuning.vulnerabilityWindow;
    rooted = false;
  }

  /// Raises elite guards around itself.
  Iterable<double> _guard() sync* {
    rooted = true;
    yield* _channel(scaledWindup(0.8));
    final n = 3 + cycle;
    for (var i = 0; i < n; i++) {
      final a = i * math.pi * 2 / n;
      final e = game.spawner.spawnSummon(
          rnd.nextBool() ? EnemyKind.walker : EnemyKind.runner, position.x + math.cos(a) * 90, position.y + math.sin(a) * 90);
      if (e == null) continue;
      // Guards are elites (a new, stronger enemy replaces the plain summon).
      final elite = game.spawner.spawn(e.kind, game.waves.wave,
          at: e.position.clone(), summoned: true, elite: EliteMod.values[rnd.nextInt(EliteMod.values.length)]);
      e.kill(silent: true);
      elite.countsForWave = false;
    }
    game.audio.summon();
    yield 0.6;
    rooted = false;
  }

  @override
  double get bodyHeight => radius * 4.2;

  @override
  void renderBody(Canvas c, double h) => paintPaleKing(c, ink, frame, cast: _cast);

  static final Map<String, HumanLook> _looks = {};
  static final HumanPose _pose = HumanPose();

  /// Tall pale figure: tattered cape, bone crown, glowing white eyes.
  static void paintPaleKing(Canvas c, Ink ink, BossFrame f, {required double cast}) {
    final h = f.height;
    final look = _looks.putIfAbsent(
      'pale',
      () => HumanLook(
        height: h,
        skin: const Color(0xFFD8D4C8),
        shirt: const Color(0xFF3A3640),
        pants: const Color(0xFF2A2630),
        robe: const Color(0xFF2E2A34),
        shoes: const Color(0xFF16141A),
        bulk: 0.75,
        armScale: 1.35,
        armThick: 0.65,
        legScale: 1.15,
        zombieFace: true,
        eye: const Color(0xFFF2EEE4),
        glowEyes: true,
      ),
    );
    final sway = math.sin(f.time * 1.6) * 0.04;
    final p = _pose
      ..reset()
      ..walk = f.walk
      ..stride = f.stride * 0.6
      ..lean = 0.05 + sway
      ..frontArm = lerpDouble(0.4, 2.3, cast)!
      ..frontElbow = lerpDouble(0.5, 0.1, cast)!
      ..backArm = lerpDouble(0.3, 2.0, cast)!
      ..backElbow = 0.3
      ..headTilt = -cast * 0.3
      ..jaw = 0.2 + cast * 0.4;
    Humanoid.paint(
      c,
      ink,
      look,
      p,
      shadow: false,
      behind: (c, j) {
        // Tattered cape hanging from the shoulders.
        final top = Offset.lerp(j.backShoulder, j.frontShoulder, 0.5)!;
        final cape = Path()
          ..moveTo(j.backShoulder.dx - h * 0.05, j.backShoulder.dy)
          ..lineTo(j.frontShoulder.dx + h * 0.03, j.frontShoulder.dy)
          ..lineTo(top.dx + h * 0.12, h * -0.02);
        for (var i = 0; i < 5; i++) {
          final x = top.dx + h * 0.12 - i * h * 0.07;
          cape.lineTo(x - h * 0.035, -h * 0.07 + (i.isEven ? 0 : h * 0.05) + math.sin(f.time * 3 + i) * h * 0.01);
        }
        cape.close();
        c.drawPath(cape, ink.f(const Color(0xFF1E1A24)));
      },
      onHead: (c, j) {
        // Bone crown with a pale glow.
        final hr = j.headRadius;
        final base = j.head + Offset(0, -hr * 0.75);
        c.drawCircle(base + Offset(0, -hr * 0.3), hr * 1.1, ink.g(f.accent, 0.35 + cast * 0.3));
        for (var i = -2; i <= 2; i++) {
          final x = base.dx + i * hr * 0.38;
          final spike = Path()
            ..moveTo(x - hr * 0.16, base.dy)
            ..lineTo(x, base.dy - hr * (0.75 + (i == 0 ? 0.35 : 0)))
            ..lineTo(x + hr * 0.16, base.dy)
            ..close();
          c.drawPath(spike, ink.f(const Color(0xFFE8E2CC)));
        }
        c.drawRect(Rect.fromLTRB(base.dx - hr * 0.95, base.dy - hr * 0.08, base.dx + hr * 0.95, base.dy + hr * 0.16), ink.f(f.accent));
      },
      front: (c, j) {
        if (cast > 0.05) {
          c.drawCircle(j.frontHand, h * 0.05 * (0.6 + cast), ink.g(f.accent, cast));
        }
      },
    );
  }
}
