import 'dart:math' as math;
import 'dart:ui';

import '../../../core/theme/palette.dart';
import '../../../core/utils/math_utils.dart';
import '../../../models/enemy_model.dart';
import '../../game_events.dart';
import '../../systems/hazard_system.dart';
import 'enemy.dart';

/// A composable enemy behaviour module. Hybrids are built by combining
/// several abilities on one enemy, so new hybrids need no new code paths.
abstract class EnemyAbility {
  /// Higher priority abilities get first chance to act each frame.
  int get priority => 0;

  /// True while this ability is busy (winding up, recovering, casting).
  bool get busy;

  void update(Enemy e, double dt);
  void onDeath(Enemy e) {}
}

// -------------------------------------------------------------- SCREAM

/// Screamer: winds up, then shrieks and makes every infected nearby faster
/// and deadlier for a few seconds.
class ScreamAbility extends EnemyAbility {
  ScreamAbility(this.spec) : _cooldown = 2 + math.Random().nextDouble() * 2;
  final ScreamSpec spec;
  double _cooldown;
  double _windup = -1;

  /// Screams so far (for tests).
  int screams = 0;

  @override
  int get priority => 2;

  @override
  bool get busy => _windup >= 0;

  @override
  void update(Enemy e, double dt) {
    _cooldown -= dt;
    if (_windup >= 0) {
      _windup += dt;
      e.castGlow = (_windup / spec.windup).clamp(0.0, 1.0);
      if (_windup >= spec.windup) {
        _windup = -1;
        e.castGlow = 0;
        _scream(e);
      }
      return;
    }
    if (_cooldown > 0 || e.anyBusy(this) || e.distanceToPlayer() > spec.triggerRange) return;
    _windup = 0;
    e.lock(spec.windup + 0.3);
  }

  void _scream(Enemy e) {
    screams++;
    _cooldown = spec.cooldown;
    final g = e.game;
    for (final h in g.grid.query(e.position.x, e.position.y, spec.radius)) {
      if (h is! Enemy || h.dead || identical(h, e)) continue;
      if (h.position.distanceTo(e.position) > spec.radius) continue;
      h.buff(spec.speedMultiplier, spec.damageMultiplier, spec.duration);
    }
    g.effects.ring(e.position.x, e.position.y, spec.radius, const Color(0xFFC0392B), life: 0.5, startScale: 0.3);
    g.effects.ring(e.position.x, e.position.y, spec.radius * 0.6, const Color(0xFFE8E2D4), life: 0.35, startScale: 0.2);
    g.audio.bossAttack();
  }
}

// --------------------------------------------------------------- MELEE

class MeleeAbility extends EnemyAbility {
  MeleeAbility(this.spec);
  final MeleeSpec spec;
  double _cooldown = 0.4;
  double _windup = -1;

  @override
  bool get busy => _windup >= 0;

  @override
  void update(Enemy e, double dt) {
    _cooldown -= dt;
    final player = e.game.player;
    final reach = e.def.attackRange + e.radius * 0.4 + player.radius;
    if (_windup >= 0) {
      _windup += dt;
      e.attackPose = (_windup / spec.windup).clamp(0, 1);
      if (_windup >= spec.windup) {
        _windup = -1;
        e.attackPose = 0;
        e.lungeTimer = 0.15;
        if (!player.isDead && e.position.distanceTo(player.position) <= reach * 1.25) {
          player.takeDamage(e.damage);
          e.game.audio.enemyAttack();
        }
        _cooldown = e.def.attackCooldown;
        if (spec.postAttackSlow > 0) e.slow(spec.postAttackSlow, spec.slowDuration);
        e.brain.onAttacked(e);
      }
      return;
    }
    if (_cooldown > 0 || e.anyBusy(this) || player.isDead) return;
    if (e.position.distanceTo(player.position) <= reach) {
      // Cannot remain invisible while attacking.
      e.stealth?.reveal(e);
      _windup = 0;
      e.lock(spec.windup);
    }
  }
}

// ---------------------------------------------------------------- SLAM

class SlamAbility extends EnemyAbility {
  SlamAbility(this.spec);
  final SlamSpec spec;
  double _cooldown = 2.5;
  double _active = -1;

  @override
  int get priority => 2;
  @override
  bool get busy => _active >= 0;

  @override
  void update(Enemy e, double dt) {
    _cooldown -= dt;
    if (_active >= 0) {
      _active += dt;
      final w = spec.windup;
      e.slamPose = _active < w ? (_active / w) : math.max(0, 1 - (_active - w) / 0.2);
      if (_active >= w + spec.recovery) {
        _active = -1;
        e.slamPose = 0;
      }
      return;
    }
    if (_cooldown > 0 || e.anyBusy(this)) return;
    if (e.distanceToPlayer() <= spec.triggerRange) {
      _active = 0;
      _cooldown = spec.cooldown;
      e.lock(spec.windup + spec.recovery);
      final dmg = e.damage * spec.damageMultiplier;
      e.game.hazards.addTelegraph(Telegraph(
        shape: TelegraphShape.circle,
        x: e.position.x,
        y: e.position.y,
        radius: spec.radius,
        duration: spec.windup,
        color: Palette.red,
        owner: e,
        onComplete: (t) {
          final g = e.game;
          g.effects.ring(t.x, t.y, spec.radius, Palette.amber, life: 0.35);
          g.effects.blood(t.x, t.y, const Color(0xFF6A5A4A), amount: 10, force: 220);
          g.cameraRig.shake(0.3);
          g.audio.bossAttack();
          final p = g.player;
          final rr = spec.radius + p.radius * 0.5;
          if (!p.isDead && dist2(p.position.x, p.position.y, t.x, t.y) < rr * rr) p.takeDamage(dmg);
        },
      ));
    }
  }
}

// ---------------------------------------------------------------- SPIT

class SpitAbility extends EnemyAbility {
  SpitAbility(this.spec);
  final SpitSpec spec;
  double _cooldown = 1.0 + math.Random().nextDouble();
  double _windup = -1;

  @override
  int get priority => 1;
  @override
  bool get busy => _windup >= 0;

  @override
  void update(Enemy e, double dt) {
    _cooldown -= dt;
    final player = e.game.player;
    if (_windup >= 0) {
      _windup += dt;
      e.attackPose = (_windup / spec.windup).clamp(0, 1);
      if (_windup >= spec.windup) {
        _windup = -1;
        e.attackPose = 0;
        _fire(e);
        _cooldown = e.def.attackCooldown;
        e.brain.onAttacked(e);
      }
      return;
    }
    if (_cooldown > 0 || e.anyBusy(this) || player.isDead) return;
    final d = e.distanceToPlayer();
    if (d <= e.def.attackRange && d > 50) {
      e.stealth?.reveal(e);
      _windup = 0;
      e.lock(spec.windup);
    }
  }

  void _fire(Enemy e) {
    final p = e.game.player;
    final d = e.distanceToPlayer();
    final flight = d / spec.projectileSpeed;
    // Lead the target: aim where the player will be.
    final tx = p.position.x + p.velocity.x * flight * 0.85;
    final ty = p.position.y + p.velocity.y * flight * 0.85;
    e.game.combat.fireToxicGlob(
      x: e.position.x,
      y: e.position.y,
      tx: tx,
      ty: ty,
      speed: spec.projectileSpeed,
      damage: e.damage,
      puddleRadius: spec.puddleRadius,
      puddleDps: spec.puddleDps * e.game.waveDamageMultiplier,
      puddleDuration: spec.puddleDuration,
    );
    e.game.audio.spit();
  }
}

// ------------------------------------------------------------- EXPLODE

class ExplodeAbility extends EnemyAbility {
  ExplodeAbility(this.spec);
  final ExplodeSpec spec;
  double fuse = -1;
  Telegraph? _tele;

  @override
  int get priority => 3;
  @override
  bool get busy => fuse >= 0;

  @override
  void update(Enemy e, double dt) {
    if (fuse >= 0) {
      fuse += dt;
      e.fuseProgress = (fuse / spec.fuse).clamp(0, 1);
      _tele?.x = e.position.x;
      _tele?.y = e.position.y;
      if (fuse >= spec.fuse) {
        _detonate(e);
        // Self-destruction: no rewards, but it counts as removed.
        e.kill(silent: true);
      }
      return;
    }
    if (!spec.selfTrigger || e.anyBusy(this) || e.game.player.isDead) return;
    if (e.distanceToPlayer() <= spec.triggerRange + e.radius) {
      fuse = 0;
      e.slow(0.35, spec.fuse + 1);
      _tele = e.game.hazards.addTelegraph(Telegraph(
        shape: TelegraphShape.circle,
        x: e.position.x,
        y: e.position.y,
        radius: spec.radius,
        duration: spec.fuse + 10, // removed manually on detonation
        color: Palette.amber,
        owner: e,
      ));
    }
  }

  void _detonate(Enemy e) {
    _tele?.cancelled = true;
    e.game.combat.explode(
      x: e.position.x,
      y: e.position.y,
      radius: spec.radius,
      damage: e.damage,
      via: DamageVia.enemyExplosion,
      hurtsPlayer: true,
      hurtsHostiles: true,
      playerDamage: e.damage,
      color: Palette.amber,
    );
  }

  @override
  void onDeath(Enemy e) {
    _tele?.cancelled = true;
    if (fuse >= spec.fuse) return; // already detonated
    if (spec.onDeath) {
      // Demolisher: delayed death blast with a clear warning.
      final g = e.game;
      final x = e.position.x, y = e.position.y;
      final dmg = e.damage;
      g.hazards.addTelegraph(Telegraph(
        shape: TelegraphShape.circle,
        x: x,
        y: y,
        radius: spec.radius,
        duration: 1.0,
        color: Palette.red,
        onComplete: (_) => g.combat.explode(
          x: x,
          y: y,
          radius: spec.radius,
          damage: dmg,
          via: DamageVia.enemyExplosion,
          hurtsPlayer: true,
          playerDamage: dmg,
          color: const Color(0xFFFF5A1F),
        ),
      ));
    } else {
      // Shot before detonating: small harmless pop.
      e.game.effects.explosion(e.position.x, e.position.y, spec.radius * 0.35, color: Palette.amber);
    }
  }
}

// ------------------------------------------------------------- STEALTH

class StealthAbility extends EnemyAbility {
  StealthAbility(this.spec) : _timer = spec.cooldown * (0.4 + math.Random().nextDouble() * 0.6);
  final StealthSpec spec;
  double _timer;
  bool hidden = false;

  @override
  bool get busy => false;

  void reveal(Enemy e) {
    if (!hidden) return;
    hidden = false;
    _timer = spec.cooldown;
    e.game.effects.sparkle(e.position.x, e.position.y, e.def.secondary, amount: 6, force: 60);
  }

  @override
  void update(Enemy e, double dt) {
    _timer -= dt;
    final target = hidden ? spec.minAlpha : 1.0;
    e.visibility += (target - e.visibility) * smoothFactor(6, dt);
    if (hidden) {
      if (_timer <= 0 || (spec.revealDistance > 0 && e.distanceToPlayer() < spec.revealDistance)) {
        reveal(e);
      }
    } else if (_timer <= 0 && !e.anyBusy(this)) {
      hidden = true;
      _timer = spec.duration;
    }
    e.stealthSpeed = hidden ? 1.15 : 1.0;
  }
}

// -------------------------------------------------------------- SUMMON

class SummonAbility extends EnemyAbility {
  SummonAbility(this.spec);
  final SummonSpec spec;
  double _cooldown = 2.5;
  double _cast = -1;
  final List<Enemy> _summons = [];

  @override
  int get priority => 1;
  @override
  bool get busy => _cast >= 0;

  @override
  void update(Enemy e, double dt) {
    _cooldown -= dt;
    if (_cast >= 0) {
      _cast += dt;
      e.castGlow = (_cast / spec.castTime).clamp(0, 1);
      if (_cast >= spec.castTime) {
        _cast = -1;
        e.castGlow = 0;
        _spawn(e);
      }
      return;
    }
    if (_cooldown > 0 || e.anyBusy(this)) return;
    _summons.removeWhere((s) => s.dead || !s.isMounted);
    if (_summons.length >= spec.maxActive) return;
    if (e.distanceToPlayer() > 700) return;
    _cast = 0;
    _cooldown = spec.cooldown;
    e.lock(spec.castTime);
    e.game.audio.summon();
    e.game.hazards.addTelegraph(Telegraph(
      shape: TelegraphShape.circle,
      x: e.position.x,
      y: e.position.y,
      radius: e.radius * 2.4,
      duration: spec.castTime,
      color: e.def.secondary,
      owner: e,
    ));
  }

  void _spawn(Enemy e) {
    final n = math.min(spec.perCast, spec.maxActive - _summons.length);
    for (var i = 0; i < n; i++) {
      final a = math.pi * 2 * i / n + e.seed;
      final x = e.position.x + math.cos(a) * (e.radius + 28);
      final y = e.position.y + math.sin(a) * (e.radius + 28);
      final s = e.game.spawner.spawnSummon(spec.kind, x, y);
      if (s != null) _summons.add(s);
    }
    e.game.effects.ring(e.position.x, e.position.y, e.radius * 3, e.def.secondary, life: 0.5);
  }
}

// -------------------------------------------------------------- CHARGE

class ChargeAbility extends EnemyAbility {
  ChargeAbility(this.spec);
  final ChargeSpec spec;
  double _cooldown = 2.5;
  double _windup = -1;
  double _charge = -1;
  double _angle = 0;
  bool _hit = false;
  Telegraph? _tele;

  @override
  int get priority => 2;
  @override
  bool get busy => _windup >= 0 || _charge >= 0;

  @override
  void update(Enemy e, double dt) {
    _cooldown -= dt;
    final p = e.game.player;
    if (_windup >= 0) {
      _windup += dt;
      // Track the player during windup.
      _angle = rotateTowards(_angle, e.angleToPlayer(), 2.5 * dt);
      e.facing = _angle;
      _tele?.angle = _angle;
      _tele?.x = e.position.x;
      _tele?.y = e.position.y;
      e.attackPose = (_windup / spec.windup).clamp(0, 1);
      if (_windup >= spec.windup) {
        _windup = -1;
        _charge = 0;
        _hit = false;
        e.attackPose = 0;
        e.game.audio.enemyAttack();
      }
      return;
    }
    if (_charge >= 0) {
      _charge += dt;
      // Reduced turning speed during charges.
      _angle = rotateTowards(_angle, e.angleToPlayer(), spec.turnRate * dt);
      e.facing = _angle;
      final s = e.speed * spec.speedMultiplier;
      e.position.x += math.cos(_angle) * s * dt;
      e.position.y += math.sin(_angle) * s * dt;
      e.lock(0.05);
      if (!_hit && !p.isDead) {
        final rr = e.radius + p.radius;
        if (e.position.distanceToSquared(p.position) < rr * rr) {
          _hit = true;
          p.takeDamage(e.damage * spec.damageMultiplier);
          e.game.cameraRig.shake(0.3);
        }
      }
      if (_charge >= spec.duration) {
        _charge = -1;
        e.lock(0.5); // recovery
        e.brain.onAttacked(e);
      }
      return;
    }
    if (_cooldown > 0 || e.anyBusy(this) || p.isDead) return;
    final d = e.distanceToPlayer();
    if (d <= spec.triggerRange && d > 90) {
      _windup = 0;
      _cooldown = spec.cooldown;
      _angle = e.angleToPlayer();
      e.lock(spec.windup);
      _tele = e.game.hazards.addTelegraph(Telegraph(
        shape: TelegraphShape.line,
        x: e.position.x,
        y: e.position.y,
        angle: _angle,
        length: e.speed * spec.speedMultiplier * spec.duration,
        width: e.radius * 2,
        duration: spec.windup,
        color: Palette.red,
        owner: e,
      ));
    }
  }
}

// ---------------------------------------------------------- TOXIC AURA

class ToxicAuraAbility extends EnemyAbility {
  ToxicAuraAbility(this.spec);
  final ToxicAuraSpec spec;
  double _cooldown = 3;

  @override
  bool get busy => false;

  @override
  void update(Enemy e, double dt) {
    _cooldown -= dt;
    if (_cooldown > 0) return;
    _cooldown = spec.cooldown;
    final r = math.Random();
    final a = r.nextDouble() * math.pi * 2;
    final d = 40 + r.nextDouble() * 120;
    e.game.hazards.addZone(DamageZone(
      x: e.position.x + math.cos(a) * d,
      y: e.position.y + math.sin(a) * d,
      radius: spec.radius,
      dps: spec.dps * e.game.waveDamageMultiplier,
      duration: spec.duration,
      color: Palette.toxin,
    ));
  }
}
