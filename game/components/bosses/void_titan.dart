import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/boss_config.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/math_utils.dart';
import '../../../models/boss_model.dart';
import '../../../models/enemy_model.dart';
import '../../systems/hazard_system.dart';
import 'boss.dart';
import 'boss_painters.dart';

/// BOSS 6 — the ultimate mutation. Four phases: void slam rings, aimed
/// projectile fans, corrupted hybrid summons, a sweeping energy beam and a
/// final void explosion. Its core is exposed during selected attacks.
class VoidTitan extends Boss {
  VoidTitan({required super.cycle, required super.position, super.random}) : super(def: BossConfig.of(BossType.voidTitan));

  double _coreExposed = 0;
  double _charge = 0;
  double _slamRaise = 0;

  @override
  List<BossMove> buildMoves() => [
        BossMove('Void Slam', _voidSlam, weightByPhase: [2.5, 1.5, 1.5, 1.2]),
        BossMove('Void Projectiles', _voidProjectiles, weightByPhase: [2, 1.5, 1.5, 1.2]),
        BossMove('Energy Beam', _energyBeam, minPhase: 2, weightByPhase: [0, 2, 1.8, 1.5]),
        BossMove('Summon Corruption', _summonCorruption, minPhase: 2, weightByPhase: [0, 1.2, 1, 0.8]),
        BossMove('Void Combo', _combo, minPhase: 3, weightByPhase: [0, 0, 2.2, 2]),
        BossMove('Void Explosion', _voidExplosion, minPhase: 4, weightByPhase: [0, 0, 0, 2.2]),
      ];

  @override
  double idleTimeForPhase(int phase) => switch (phase) { 1 => 1.8, 2 => 1.4, 3 => 1.0, _ => 0.6 };

  @override
  void onPhaseChanged(int newPhase) {
    if (newPhase == 4) game.hud.flashMessage('MAXIMUM AGGRESSION', color: Palette.red);
  }

  @override
  void tick(double dt) {
    if (_coreExposed > 0) {
      _coreExposed -= dt;
      // Weakness: exposed core takes increased damage.
      makeVulnerable(0.05, BossTuning.coreExposedMultiplier);
    }
    super.tick(dt);
  }

  @override
  void idleMovement(double dt) {
    chasePlayer(phase >= 4 ? 1.3 : 1);
    _slamRaise = math.max(0, _slamRaise - dt * 3);
    _charge = math.max(0, _charge - dt * 2);
  }

  Iterable<double> _voidSlam() sync* {
    rooted = true;
    final w = scaledWindup(1.0);
    telegraphCircle(position.x, position.y, 150, w, color: def.accent);
    var t = 0.0;
    while (t < w) {
      t += dt;
      _slamRaise = (t / w).clamp(0, 1);
      yield 0;
    }
    _slamRaise = 0;
    game.effects.explosion(position.x, position.y, 120, color: def.accent, core: Palette.blood);
    game.cameraRig.shake(0.6);
    game.audio.bossAttack();
    hitCircle(position.x, position.y, 150, contactDamage * 1.3);
    final rings = math.min(4, phase);
    for (var i = 0; i < rings; i++) {
      game.hazards.addRing(ShockRing(
        x: position.x,
        y: position.y,
        maxRadius: BossTuning.voidRingMaxRadius,
        speed: BossTuning.voidRingSpeed,
        damage: contactDamage * 0.7,
        color: def.accent,
        radius: 60.0 - i * 110, // staggered start => successive rings
      ));
    }
    final rec = phase >= 4 ? 0.5 : 1.0;
    yield rec;
  }

  Iterable<double> _voidProjectiles() sync* {
    rooted = true;
    final volleys = phase >= 3 ? 2 : 1;
    for (var v = 0; v < volleys; v++) {
      var t = 0.0;
      while (t < 0.5) {
        t += dt;
        _charge = t / 0.5;
        yield 0;
      }
      final p = game.player;
      final d = distanceToPlayer();
      final speed = BossTuning.voidProjectileSpeed;
      // Alternate current position / predicted movement.
      final lead = v.isEven ? 0.0 : d / speed;
      final tx = p.position.x + p.velocity.x * lead;
      final ty = p.position.y + p.velocity.y * lead;
      final base = math.atan2(ty - position.y, tx - position.x);
      final n = BossTuning.voidProjectileCount + cycle * 2;
      for (var i = 0; i < n; i++) {
        final a = base + (i - (n - 1) / 2) * 0.16;
        game.combat.fireOrb(
          x: position.x + math.cos(a) * radius,
          y: position.y + math.sin(a) * radius,
          angle: a,
          speed: speed,
          damage: contactDamage * 0.6,
          radius: 11,
          life: 4,
          color: def.accent,
        );
      }
      game.audio.spit();
      _charge = 0;
      yield 0.35;
    }
    yield 0.5;
  }

  Iterable<double> _energyBeam() sync* {
    rooted = true;
    var a = angleToPlayer();
    final w = scaledWindup(BossTuning.beamWindup);
    const len = 950.0;
    final tele = telegraphLine(position.x, position.y, a, len, BossTuning.beamWidth * 1.4, w, color: Palette.blood);
    _coreExposed = w + BossTuning.beamDuration + 0.6;
    var t = 0.0;
    while (t < w) {
      t += dt;
      // Slow tracking during the charge, then it commits.
      if (t < w * 0.7) a = rotateTowards(a, angleToPlayer(), 1.2 * dt);
      tele
        ..angle = a
        ..x = position.x
        ..y = position.y;
      facing = a;
      _charge = (t / w).clamp(0, 1);
      yield 0;
    }
    game.audio.bossAttack();
    game.cameraRig.shake(0.4);
    final beam = game.hazards.addBeam(Beam(
      x: position.x,
      y: position.y,
      angle: a,
      length: len,
      width: BossTuning.beamWidth,
      dps: BossTuning.beamDps * damageScale,
      duration: BossTuning.beamDuration * (phase >= 3 ? 1.4 : 1),
      color: Palette.blood,
      owner: this,
    ));
    t = 0;
    final sweep = phase >= 3 ? 0.55 : 0.3;
    while (t < beam.duration) {
      t += dt;
      // Slow sweep toward the player.
      a = rotateTowards(a, angleToPlayer(), sweep * dt);
      beam
        ..angle = a
        ..x = position.x
        ..y = position.y;
      facing = a;
      yield 0;
    }
    _charge = 0;
    yield 0.6;
  }

  Iterable<double> _summonCorruption() sync* {
    rooted = true;
    _coreExposed = 1.6;
    telegraphCircle(position.x, position.y, radius * 2.2, 1.2, color: def.accent);
    game.audio.summon();
    var t = 0.0;
    while (t < 1.2) {
      t += dt;
      _charge = t / 1.2;
      yield 0;
    }
    final hybrids = waveKinds(hybrids: true);
    final kinds = hybrids.isEmpty || hybrids.length == 1 && hybrids.first == EnemyKind.walker
        ? [EnemyKind.blastRunner, EnemyKind.shadowHunter]
        : hybrids;
    summon(kinds, 2 + (phase >= 3 ? 1 : 0), BossTuning.titanMaxSummons);
    _charge = 0;
    yield 0.5;
  }

  Iterable<double> _combo() sync* {
    yield* _voidSlam();
    yield* _voidProjectiles();
  }

  Iterable<double> _voidExplosion() sync* {
    rooted = true;
    final w = scaledWindup(BossTuning.voidExplosionWindup);
    final x = position.x, y = position.y;
    game.hud.flashMessage('VOID EXPLOSION — RUN!', color: Palette.red);
    telegraphCircle(x, y, BossTuning.voidExplosionRadius, w, color: Palette.red);
    _coreExposed = w + 1.2;
    var t = 0.0;
    while (t < w) {
      t += dt;
      _charge = (t / w).clamp(0, 1);
      yield 0;
    }
    game.effects.explosion(x, y, BossTuning.voidExplosionRadius * 0.8, color: def.accent, core: Palette.white);
    game.cameraRig.shake(1);
    hitCircle(x, y, BossTuning.voidExplosionRadius, contactDamage * 2.2);
    game.hazards.addZone(DamageZone(
      x: x,
      y: y,
      radius: BossTuning.voidExplosionRadius * 0.45,
      dps: 25 * damageScale,
      duration: 4,
      color: def.accent,
    ));
    _charge = 0;
    yield 1.2;
  }

  // --------------------------------------------------------------- visual

  @override
  double get bodyHeight => radius * 2.7;

  @override
  void renderBody(Canvas c, double h) => BossPainters.voidTitan(c, ink, frame,
      slamRaise: _slamRaise, charge: _charge, coreOpen: _coreExposed > 0 ? 1.0 : _charge * 0.5, phase: phase);
}
