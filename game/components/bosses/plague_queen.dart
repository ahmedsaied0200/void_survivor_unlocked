import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/boss_config.dart';
import '../../../core/theme/palette.dart';
import '../../../models/boss_model.dart';
import '../../../models/enemy_model.dart';
import '../../systems/hazard_system.dart';
import 'boss.dart';
import 'boss_painters.dart';

/// BOSS 2 — ranged battlefield control: acid rain, toxic bursts and
/// infected spawns. Vulnerable (immobile) while summoning and preparing.
class PlagueQueen extends Boss {
  PlagueQueen({required super.cycle, required super.position, super.random}) : super(def: BossConfig.of(BossType.plagueQueen));

  double _cast = 0;
  double _strafe = 1;
  double _strafeTimer = 0;

  @override
  List<BossMove> buildMoves() => [
        BossMove('Toxic Volley', _toxicVolley, weightByPhase: [3, 1.5, 1.5]),
        BossMove('Acid Rain', _acidRain, weightByPhase: [1.5, 2.5, 3]),
        BossMove('Plague Burst', _plagueBurst, weightByPhase: [1, 1.5, 2]),
        BossMove('Infected Spawn', _infectedSpawn, weightByPhase: [0.8, 2, 2]),
      ];

  @override
  double idleTimeForPhase(int phase) => switch (phase) { 1 => 1.6, 2 => 1.2, _ => 0.6 };

  @override
  void idleMovement(double dt) {
    _strafeTimer -= dt;
    if (_strafeTimer <= 0) {
      _strafeTimer = 2 + rnd.nextDouble() * 2;
      _strafe = -_strafe;
    }
    // Phase 3: more aggressive positioning (closer).
    kitePlayer(phase >= 3 ? 190 : 260, 1, strafe: _strafe);
    _cast = math.max(0, _cast - dt * 3);
  }

  void _zone(double x, double y, double r, double duration) {
    game.hazards.addZone(DamageZone(
      x: x,
      y: y,
      radius: r,
      dps: 14 * damageScale,
      duration: duration,
      color: Palette.toxin,
    ));
  }

  Iterable<double> _toxicVolley() sync* {
    rooted = true;
    final shots = 3 + (phase >= 2 ? 2 : 0);
    for (var i = 0; i < shots; i++) {
      _cast = 1;
      final p = game.player;
      final d = distanceToPlayer();
      final lead = d / 220;
      final spread = (i - (shots - 1) / 2) * 50.0;
      final a = angleToPlayer() + math.pi / 2;
      game.combat.fireToxicGlob(
        x: position.x,
        y: position.y,
        tx: p.position.x + p.velocity.x * lead + math.cos(a) * spread,
        ty: p.position.y + p.velocity.y * lead + math.sin(a) * spread,
        speed: 230,
        damage: contactDamage * 0.7,
        puddleRadius: 44,
        puddleDps: 12 * damageScale,
        puddleDuration: phase >= 2 ? 4 : 2.5,
      );
      game.audio.spit();
      yield 0.18;
    }
    yield 0.5;
  }

  Iterable<double> _acidRain() sync* {
    rooted = true;
    _cast = 1;
    final drops = BossTuning.acidRainDrops + phase + cycle;
    final p = game.player.position;
    final w = scaledWindup(BossTuning.acidWindup);
    for (var i = 0; i < drops; i++) {
      // First drop on the player, others scattered around them.
      final a = rnd.nextDouble() * math.pi * 2;
      final d = i == 0 ? 0.0 : 60 + rnd.nextDouble() * 200;
      final x = p.x + math.cos(a) * d, y = p.y + math.sin(a) * d;
      telegraphCircle(x, y, BossTuning.acidDropRadius, w + i * 0.06, color: Palette.toxin, onComplete: (t) {
        game.effects.toxicSplash(t.x, t.y, BossTuning.acidDropRadius);
        hitCircle(t.x, t.y, BossTuning.acidDropRadius, contactDamage * 0.9);
        _zone(t.x, t.y, BossTuning.acidDropRadius * 0.8, phase >= 2 ? 5 : 3);
      });
    }
    game.audio.bossAttack();
    yield w * 0.6;
    _cast = 0;
    yield 0.6;
  }

  Iterable<double> _plagueBurst() sync* {
    rooted = true;
    final w = scaledWindup(0.9);
    final x = position.x, y = position.y;
    telegraphCircle(x, y, BossTuning.plagueBurstRadius, w, color: Palette.toxin);
    var t = 0.0;
    while (t < w) {
      t += dt;
      _cast = t / w;
      yield 0;
    }
    _cast = 0;
    game.effects.explosion(x, y, BossTuning.plagueBurstRadius * 0.6, color: Palette.toxin, core: const Color(0xFFD8FFB0));
    game.cameraRig.shake(0.35);
    hitCircle(x, y, BossTuning.plagueBurstRadius, contactDamage * 1.2);
    // Hazardous ground ring.
    final n = 6 + phase * 2;
    for (var i = 0; i < n; i++) {
      final a = i * math.pi * 2 / n;
      final d = BossTuning.plagueBurstRadius * 0.75;
      _zone(x + math.cos(a) * d, y + math.sin(a) * d, 46, 4 + phase.toDouble());
    }
    makeVulnerable(1.0, 1.2);
    yield 1.0;
  }

  Iterable<double> _infectedSpawn() sync* {
    rooted = true;
    // Weakness: immobile and exposed while summoning.
    makeVulnerable(1.4, 1.3);
    telegraphCircle(position.x, position.y, radius * 2.4, 1.2, color: Palette.toxin);
    game.audio.summon();
    var t = 0.0;
    while (t < 1.2) {
      t += dt;
      _cast = t / 1.2;
      yield 0;
    }
    final kinds = <EnemyKind>[EnemyKind.walker, EnemyKind.runner, if (game.waves.wave >= 6) EnemyKind.spitter];
    summon(kinds, BossTuning.queenSpawnCount + (phase >= 2 ? 2 : 0), BossTuning.queenMaxSummons);
    game.effects.ring(position.x, position.y, radius * 3, Palette.toxin, life: 0.5);
    _cast = 0;
    yield 0.4;
  }

  // --------------------------------------------------------------- visual

  @override
  double get bodyHeight => radius * 3.4;

  @override
  void renderBody(Canvas c, double h) => BossPainters.plagueQueen(c, ink, frame, cast: _cast);
}
