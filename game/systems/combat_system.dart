import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/config/ammo_config.dart';
import '../../core/config/economy_config.dart';
import '../../core/config/game_config.dart';
import '../../core/config/grenade_type_config.dart';
import '../../core/config/view_config.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/math_utils.dart';
import '../../models/weapon_model.dart';
import '../components/enemies/enemy.dart';
import '../components/enemies/hostile.dart';
import '../game_events.dart';
import '../void_survivor_game.dart';
import '../world/obstacle_field.dart';
import 'hazard_system.dart';

class _Bullet {
  double x = 0, y = 0, vx = 0, vy = 0;
  double damage = 0, range = 0, traveled = 0, minFalloff = 1;
  int pierceLeft = 0;
  WeaponId weapon = WeaponId.pistol;
  Color color = Palette.accent;
  double length = 14, width = 3;
  final List<Hostile?> hits = List.filled(8, null);
  int hitCount = 0;
  bool crit = false;
  WeaponKind kind = WeaponKind.bullet;
  double burnDps = 0, burnSeconds = 0;
  double slowFactor = 1, slowSeconds = 0;
  double explosiveRadius = 0;
  double knock = 40;

  /// Explosive special ammo: small quiet blast on every hit.
  bool ammoBlast = false;
}

/// Short-lived arc drawn for a melee swing.
class _Slash {
  _Slash(this.x, this.y, this.angle, this.range, this.half);
  final double x, y, angle, range, half;
  double t = 0;
}

/// What happens when an enemy projectile lands.
enum EnemyShotKind { toxic, void_ }

class _EnemyShot {
  double x = 0, y = 0, vx = 0, vy = 0;
  double damage = 0, radius = 6, life = 0, totalLife = 0;
  double tx = 0, ty = 0; // target point (toxic shots land there)
  bool landsAtTarget = false;
  EnemyShotKind kind = EnemyShotKind.toxic;
  double puddleRadius = 0, puddleDps = 0, puddleDuration = 0;
  Color color = Palette.toxin;
}

class _Grenade {
  double sx = 0, sy = 0, ex = 0, ey = 0;
  double t = 0, flight = 0.45, fuse = 0;
  double damage = 0, radius = 0;
  GrenadeType type = GrenadeType.frag;

  /// Sticky bombs follow the infected they landed on.
  Hostile? stuckTo;

  /// Cluster bomblets do not split again.
  bool bomblet = false;
}

/// Burning ground left by a molotov; hurts and ignites infected inside.
class _Fire {
  _Fire(this.x, this.y, this.radius, this.dps, this.life);
  final double x, y, radius, dps;
  double life;
  double tick = 0;
  final double total = GrenadeTypeConfig.molotovSeconds;
}

/// Owns every projectile in the game and resolves damage.
class CombatSystem extends Component with HasGameReference<VoidSurvivorGame> {
  CombatSystem() : super(priority: 50);

  static const int maxBullets = 260;
  static const int maxEnemyShots = 90;

  final List<_Bullet> _bullets = List.generate(maxBullets, (_) => _Bullet());
  int _bulletCount = 0;
  final List<_EnemyShot> _shots = List.generate(maxEnemyShots, (_) => _EnemyShot());
  int _shotCount = 0;
  final List<_Grenade> _grenades = [];
  final List<_Fire> _fires = [];
  final math.Random _rnd = math.Random();

  int get activeFires => _fires.length;
  final List<_Slash> _slashes = [];

  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _fill = Paint();
  final Paint _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

  int get activeBullets => _bulletCount;

  // ------------------------------------------------------------------ API

  void firePlayerBullet({
    required double x,
    required double y,
    required double angle,
    required WeaponStats stats,
    double damageMul = 1,
    int extraPierce = 0,
    bool crit = false,
    AmmoType? ammo,
  }) {
    if (_bulletCount >= maxBullets) return;
    final b = _bullets[_bulletCount++];
    final d = stats.def;
    b
      ..x = x
      ..y = y
      ..vx = math.cos(angle) * d.projectileSpeed
      ..vy = math.sin(angle) * d.projectileSpeed
      ..damage = stats.damage * damageMul
      ..crit = crit
      ..range = stats.range
      ..traveled = 0
      ..minFalloff = d.minFalloff
      ..pierceLeft = d.pierce + extraPierce
      ..weapon = d.id
      ..color = d.color
      ..length = d.projectileLength
      ..width = d.projectileWidth
      ..kind = d.kind
      ..burnDps = d.burnDps
      ..burnSeconds = d.burnSeconds
      ..slowFactor = d.slowFactor
      ..slowSeconds = d.slowSeconds
      ..explosiveRadius = stats.explosiveRadius
      ..knock = d.knockback
      ..ammoBlast = false
      ..hitCount = 0;
    switch (ammo) {
      case null:
        break;
      case AmmoType.incendiary:
        b
          ..burnDps = math.max(b.burnDps, b.damage * AmmoConfig.burnShare)
          ..burnSeconds = math.max(b.burnSeconds, AmmoConfig.burnSeconds);
      case AmmoType.armorPiercing:
        b
          ..damage *= AmmoConfig.piercingDamage
          ..pierceLeft += AmmoConfig.extraPierce;
      case AmmoType.explosive:
        b.ammoBlast = true;
      case AmmoType.cryo:
        b
          ..slowFactor = math.min(b.slowFactor, AmmoConfig.slowFactor)
          ..slowSeconds = math.max(b.slowSeconds, AmmoConfig.slowSeconds);
    }
    if (ammo != null) b.color = AmmoConfig.of(ammo).color;
  }

  void addSlash(double x, double y, double angle, double range, double halfArc) =>
      _slashes.add(_Slash(x, y, angle, range, halfArc));

  void _detonate(_Bullet b, double x, double y) {
    explode(x: x, y: y, radius: b.explosiveRadius, damage: b.damage * 0.6, via: DamageVia.weapon, weapon: b.weapon);
  }

  /// Fires an arcing toxic glob that lands at (tx, ty) and leaves a puddle.
  void fireToxicGlob({
    required double x,
    required double y,
    required double tx,
    required double ty,
    required double speed,
    required double damage,
    required double puddleRadius,
    required double puddleDps,
    required double puddleDuration,
  }) {
    final s = _spawnShot();
    if (s == null) return;
    final dx = tx - x, dy = ty - y;
    final d = math.max(1.0, math.sqrt(dx * dx + dy * dy));
    s
      ..x = x
      ..y = y
      ..vx = dx / d * speed
      ..vy = dy / d * speed
      ..tx = tx
      ..ty = ty
      ..landsAtTarget = true
      ..life = d / speed
      ..totalLife = d / speed
      ..damage = damage
      ..radius = 8
      ..kind = EnemyShotKind.toxic
      ..puddleRadius = puddleRadius
      ..puddleDps = puddleDps
      ..puddleDuration = puddleDuration
      ..color = Palette.toxin;
  }

  /// Fires a straight projectile that hits the player on contact.
  void fireOrb({
    required double x,
    required double y,
    required double angle,
    required double speed,
    required double damage,
    double radius = 9,
    double life = 3.5,
    Color color = Palette.steel,
  }) {
    final s = _spawnShot();
    if (s == null) return;
    s
      ..x = x
      ..y = y
      ..vx = math.cos(angle) * speed
      ..vy = math.sin(angle) * speed
      ..landsAtTarget = false
      ..life = life
      ..damage = damage
      ..radius = radius
      ..kind = EnemyShotKind.void_
      ..color = color;
  }

  void throwGrenade(double sx, double sy, double ex, double ey, double damage, double radius,
      {GrenadeType type = GrenadeType.frag, Hostile? target}) {
    _grenades.add(_Grenade()
      ..sx = sx
      ..sy = sy
      ..ex = ex
      ..ey = ey
      ..damage = damage
      ..radius = radius
      ..type = type
      ..stuckTo = type == GrenadeType.sticky ? target : null
      ..fuse = type == GrenadeType.sticky ? GrenadeTypeConfig.stickyFuse : GrenadeConfig.fuse);
  }

  /// Area damage. Returns number of hostiles killed.
  int explode({
    required double x,
    required double y,
    required double radius,
    required double damage,
    required DamageVia via,
    bool hurtsPlayer = false,
    bool hurtsHostiles = true,
    double bossMultiplier = 1,
    double playerDamage = 0,
    Color color = Palette.amber,
    WeaponId? weapon,

    /// Small frequent blasts (explosive ammo): no shake, sound or rumble.
    bool quiet = false,
  }) {
    game.effects.explosion(x, y, radius, color: color);
    if (!quiet) {
      game.cameraRig.shake(math.min(0.55, radius / 380));
      game.audio.explosion();
      game.haptics.heavy();
    }
    game.obstacles?.onExplosion(x, y, radius);
    var kills = 0;
    if (hurtsHostiles) {
      final list = game.grid.query(x, y, radius);
      // Copy because kills may modify state during iteration.
      final targets = List<Hostile>.of(list);
      final from = Vector2(x, y);
      for (final h in targets) {
        if (h.dead) continue;
        final rr = radius + h.radius;
        final d2 = dist2(h.position.x, h.position.y, x, y);
        if (d2 > rr * rr) continue;
        // Mild falloff toward the edge.
        final falloff = 1 - 0.35 * (math.sqrt(d2) / rr);
        final mult = h.isBoss ? bossMultiplier : 1.0;
        h.applyDamage(damage * falloff * mult, via: via, weapon: weapon, knock: 260, from: from);
        if (h.dead) kills++;
      }
    }
    final immune = via == DamageVia.hazard && game.mods.barrelImmune;
    if (hurtsPlayer && !immune && !game.player.isDead) {
      final p = game.player;
      final rr = radius + p.radius * 0.5;
      if (dist2(p.position.x, p.position.y, x, y) < rr * rr) {
        p.takeDamage((playerDamage > 0 ? playerDamage : damage) * game.mods.blastTakenMul, ignoreInvulnerability: true);
      }
    }
    return kills;
  }

  void clear() {
    _bulletCount = 0;
    _shotCount = 0;
    _grenades.clear();
    _fires.clear();
  }

  _EnemyShot? _spawnShot() {
    if (_shotCount >= maxEnemyShots) return null;
    return _shots[_shotCount++];
  }

  // ----------------------------------------------------------------- loop

  @override
  void update(double dt) {
    for (var i = _slashes.length - 1; i >= 0; i--) {
      _slashes[i].t += dt;
      if (_slashes[i].t > 0.16) _slashes.removeAt(i);
    }
    _updateBullets(dt);
    _updateEnemyShots(dt);
    _updateGrenades(dt);
  }

  void _updateBullets(double dt) {
    final grid = game.grid;
    var i = 0;
    while (i < _bulletCount) {
      final b = _bullets[i];
      final ox = b.x, oy = b.y;
      final stepX = b.vx * dt, stepY = b.vy * dt;
      final step = math.sqrt(stepX * stepX + stepY * stepY);
      b.x += stepX;
      b.y += stepY;
      b.traveled += step;

      var alive = b.traveled < b.range &&
          b.x > -20 && b.y > -20 && b.x < WorldConfig.width + 20 && b.y < WorldConfig.height + 20;

      if (alive) {
        // Cover stops bullets: shorten the sweep to the point of impact.
        final obs = game.obstacles;
        var ex = b.x, ey = b.y;
        Obstacle? wallHit;
        if (obs != null) {
          final t = obs.raycast(ox, oy, b.x, b.y);
          if (t <= 1) {
            wallHit = obs.lastHit;
            ex = ox + stepX * t;
            ey = oy + stepY * t;
          }
        }
        // Swept segment test: no tunnelling through enemies at high speed.
        final mx = (ox + b.x) / 2, my = (oy + b.y) / 2;
        final candidates = grid.query(mx, my, step / 2 + 10);
        Hostile? best;
        var bestD = double.infinity;
        for (var k = 0; k < candidates.length; k++) {
          final h = candidates[k];
          if (h.dead || h.intangible || _alreadyHit(b, h)) continue;
          final rr = h.radius + b.width;
          final d2 = pointSegmentDist2(h.position.x, h.position.y, ox, oy, ex, ey);
          if (d2 > rr * rr) continue;
          final along = dist2(h.position.x, h.position.y, ox, oy);
          if (along < bestD) {
            bestD = along;
            best = h;
          }
        }
        if (best != null) {
          final f = b.traveled / b.range;
          final falloff = 1 - (1 - b.minFalloff) * f.clamp(0.0, 1.0);
          final angle = math.atan2(b.vy, b.vx);
          best.applyDamage(b.damage * falloff,
              via: DamageVia.weapon, weapon: b.weapon, knock: b.knock, from: Vector2(ox, oy));
          if (b.crit) game.effects.text('CRIT', best.position.x, best.headY - 12, Palette.amber, size: 12, life: 0.5);
          if (b.burnDps > 0) best.ignite(b.burnDps, b.burnSeconds, b.weapon);
          if (b.slowSeconds > 0 && best is Enemy && !best.dead) best.slow(b.slowFactor, b.slowSeconds);
          // Effects appear on the body, where the lifted bullet is drawn.
          final hx = best.position.x - math.cos(angle) * best.radius;
          final hy = best.hitY - math.sin(angle) * best.radius * 0.5;
          if (b.kind != WeaponKind.flame) {
            game.effects.impact(hx, hy, angle, const Color(0xFF8A1A14));
            game.effects.blood(hx, hy, const Color(0xFF6E120E), amount: 2, force: 90);
          }
          if (b.ammoBlast) {
            explode(
                x: best.position.x,
                y: best.position.y,
                radius: AmmoConfig.blastRadius,
                damage: b.damage * AmmoConfig.blastDamage,
                via: DamageVia.weapon,
                weapon: b.weapon,
                quiet: true,
                color: AmmoConfig.of(AmmoType.explosive).color);
          }
          if (b.explosiveRadius > 0) {
            _detonate(b, hx, hy);
            alive = false;
          } else if (b.pierceLeft > 0 && b.hitCount < b.hits.length) {
            b.pierceLeft--;
            b.hits[b.hitCount++] = best;
          } else {
            alive = false;
          }
        }
        if (alive && wallHit != null) {
          obs!.damage(wallHit, b.damage);
          if (b.explosiveRadius > 0) {
            _detonate(b, ex, ey);
          } else if (b.kind != WeaponKind.flame) {
            game.effects.impact(ex, ey - ViewConfig.bodyLift, math.atan2(b.vy, b.vx), const Color(0xFF9A948A));
          }
          alive = false;
        }
      }

      if (!alive) {
        _bulletCount--;
        _bullets[i] = _bullets[_bulletCount];
        _bullets[_bulletCount] = b;
        continue;
      }
      i++;
    }
  }

  bool _alreadyHit(_Bullet b, Hostile h) {
    for (var i = 0; i < b.hitCount; i++) {
      if (identical(b.hits[i], h)) return true;
    }
    return false;
  }

  void _updateEnemyShots(double dt) {
    final p = game.player;
    var i = 0;
    while (i < _shotCount) {
      final s = _shots[i];
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      s.life -= dt;
      var alive = true;

      if (s.landsAtTarget) {
        // Lobbed: only resolves on landing; direct hit if the player is
        // still standing where it lands.
        if (s.life <= 0) {
          if (!p.isDead) {
            final rr = s.puddleRadius * 0.6 + p.radius;
            if (dist2(s.tx, s.ty, p.position.x, p.position.y) < rr * rr) p.takeDamage(s.damage);
          }
          s
            ..x = s.tx
            ..y = s.ty;
          _impactShot(s);
          alive = false;
        }
      } else {
        if (!p.isDead) {
          final rr = s.radius + p.radius * 0.8;
          if (dist2(s.x, s.y, p.position.x, p.position.y) < rr * rr) {
            p.takeDamage(s.damage);
            _impactShot(s);
            alive = false;
          }
        }
        if (alive && (s.life <= 0 || s.x < 0 || s.y < 0 || s.x > WorldConfig.width || s.y > WorldConfig.height)) {
          alive = false;
        }
        if (alive && (game.obstacles?.overlaps(s.x, s.y, s.radius * 0.5) ?? false)) {
          _impactShot(s);
          alive = false;
        }
      }
      if (!alive) {
        _shotCount--;
        _shots[i] = _shots[_shotCount];
        _shots[_shotCount] = s;
        continue;
      }
      i++;
    }
  }

  void _impactShot(_EnemyShot s) {
    switch (s.kind) {
      case EnemyShotKind.toxic:
        game.effects.toxicSplash(s.x, s.y, s.puddleRadius);
        if (s.puddleRadius > 0) {
          game.hazards.addZone(DamageZone(
            x: s.x,
            y: s.y,
            radius: s.puddleRadius,
            dps: s.puddleDps,
            duration: s.puddleDuration,
            color: Palette.toxin,
          ));
        }
      case EnemyShotKind.void_:
        game.effects.impact(s.x, s.y - ViewConfig.bodyLift, math.atan2(s.vy, s.vx), s.color);
    }
  }

  void _updateGrenades(double dt) {
    for (var i = _grenades.length - 1; i >= 0; i--) {
      final g = _grenades[i];
      final stuck = g.stuckTo;
      if (stuck != null && !stuck.dead) {
        // Home in on the target in flight, then ride along with it.
        g
          ..ex = stuck.position.x
          ..ey = stuck.position.y;
      }
      if (g.t < g.flight) {
        g.t = math.min(g.flight, g.t + dt);
      } else {
        g.fuse -= dt;
        if (g.fuse <= 0) {
          _grenades.removeAt(i);
          _detonateGrenade(g);
        }
      }
    }
    for (var i = _fires.length - 1; i >= 0; i--) {
      final f = _fires[i];
      f.life -= dt;
      if (f.life <= 0) {
        _fires.removeAt(i);
        continue;
      }
      f.tick += dt;
      if (f.tick < 0.25) continue;
      f.tick -= 0.25;
      for (final h in List<Hostile>.of(game.grid.query(f.x, f.y, f.radius))) {
        if (h.dead || dist2(h.position.x, h.position.y, f.x, f.y) > (f.radius + h.radius) * (f.radius + h.radius)) continue;
        h.applyDamage(f.dps * 0.25 * (h.isBoss ? GrenadeConfig.bossDamageMultiplier : 1), via: DamageVia.grenade);
        if (!h.dead) h.ignite(f.dps * 0.4, 1.5, WeaponId.flamethrower);
      }
    }
  }

  void _detonateGrenade(_Grenade g) {
    final color = GrenadeTypeConfig.of(g.type).color;
    var kills = 0;
    switch (g.type) {
      case GrenadeType.frag:
        kills = _blast(g.ex, g.ey, g.radius, g.damage);
      case GrenadeType.molotov:
        kills = _blast(g.ex, g.ey, g.radius * 0.6, g.damage * GrenadeTypeConfig.molotovImpact, color: color);
        _fires.add(_Fire(g.ex, g.ey, g.radius * GrenadeTypeConfig.molotovRadius, g.damage * GrenadeTypeConfig.molotovDps, GrenadeTypeConfig.molotovSeconds));
      case GrenadeType.flash:
        final r = g.radius * GrenadeTypeConfig.flashRadius;
        kills = _blast(g.ex, g.ey, r * 0.5, g.damage * GrenadeTypeConfig.flashImpact, color: color);
        for (final h in game.grid.query(g.ex, g.ey, r)) {
          if (h.dead || h.isBoss || dist2(h.position.x, h.position.y, g.ex, g.ey) > r * r) continue;
          if (h is Enemy) h.lock(GrenadeTypeConfig.flashStun);
        }
        game.effects.ring(g.ex, g.ey, r, color, life: 0.5, startScale: 0.6);
        game.hud.damageFlash(0);
      case GrenadeType.sticky:
        kills = _blast(g.ex, g.ey, g.radius * GrenadeTypeConfig.stickyRadius, g.damage * GrenadeTypeConfig.stickyDamage, color: color);
      case GrenadeType.cluster:
        kills = _blast(g.ex, g.ey, g.radius * GrenadeTypeConfig.clusterRadius, g.damage * (g.bomblet ? 1 : GrenadeTypeConfig.clusterImpact));
        if (!g.bomblet) {
          for (var k = 0; k < GrenadeTypeConfig.bomblets; k++) {
            final a = k * math.pi * 2 / GrenadeTypeConfig.bomblets + _rnd.nextDouble() * 0.6;
            final d = g.radius * (0.8 + _rnd.nextDouble() * 0.8);
            _grenades.add(_Grenade()
              ..sx = g.ex
              ..sy = g.ey
              ..ex = g.ex + math.cos(a) * d
              ..ey = g.ey + math.sin(a) * d
              ..flight = 0.3
              ..fuse = 0.15 + k * 0.06
              ..damage = g.damage * GrenadeTypeConfig.bombletDamage
              ..radius = g.radius * GrenadeTypeConfig.bombletRadius
              ..type = GrenadeType.cluster
              ..bomblet = true);
          }
        }
    }
    if (!g.bomblet) game.events.emit(GrenadeExplodedEvent(kills));
  }

  int _blast(double x, double y, double radius, double damage, {Color color = Palette.amber}) => explode(
        x: x,
        y: y,
        radius: radius,
        damage: damage,
        via: DamageVia.grenade,
        bossMultiplier: GrenadeConfig.bossDamageMultiplier,
        color: color,
      );

  // --------------------------------------------------------------- render

  @override
  void render(Canvas canvas) {
    // Projectiles fly at chest height: drawn lifted above their ground
    // position, which is where collisions are tested.
    canvas.save();
    canvas.translate(0, -ViewConfig.bodyLift);
    for (var i = 0; i < _bulletCount; i++) {
      final b = _bullets[i];
      if (b.kind == WeaponKind.flame) {
        // Fire puff: grows and darkens as it travels.
        final f = (b.traveled / b.range).clamp(0.0, 1.0);
        final c = f < 0.5
            ? Color.lerp(const Color(0xFFF6D46A), const Color(0xFFE8762A), f * 2)!
            : Color.lerp(const Color(0xFFE8762A), const Color(0xFF5A2A1C), (f - 0.5) * 2)!;
        _fill.color = c.withValues(alpha: 0.75 * (1 - f * 0.8));
        canvas.drawCircle(Offset(b.x, b.y), b.width * (0.6 + 1.7 * f), _fill);
        continue;
      }
      final speed = math.sqrt(b.vx * b.vx + b.vy * b.vy);
      final nx = b.vx / speed, ny = b.vy / speed;
      final tail = Offset(b.x - nx * b.length, b.y - ny * b.length);
      final head = Offset(b.x, b.y);
      // Thin tracer: faint smoke trail + hot streak.
      _stroke
        ..color = const Color(0x22D8D0C0)
        ..strokeWidth = b.width * 1.6;
      canvas.drawLine(Offset(b.x - nx * b.length * 1.8, b.y - ny * b.length * 1.8), head, _stroke);
      _stroke
        ..color = b.color.withValues(alpha: 0.9)
        ..strokeWidth = b.width * 0.8;
      canvas.drawLine(tail, head, _stroke);
    }

    for (var i = 0; i < _shotCount; i++) {
      final s = _shots[i];
      var drawY = s.y;
      if (s.landsAtTarget) {
        // Lobbed globs arc from the mouth down to the floor.
        final t = s.totalLife <= 0 ? 1.0 : (1 - s.life / s.totalLife).clamp(0.0, 1.0);
        drawY += ViewConfig.bodyLift * t - math.sin(t * math.pi) * 40;
        _fill.color = const Color(0x55000000);
        canvas.drawCircle(Offset(s.x, s.y + ViewConfig.bodyLift), s.radius * 0.8, _fill);
      }
      _glow.color = s.color.withValues(alpha: 0.6);
      canvas.drawCircle(Offset(s.x, drawY), s.radius * 1.6, _glow);
      _fill.color = s.color;
      canvas.drawCircle(Offset(s.x, drawY), s.radius, _fill);
      _fill.color = Palette.white.withValues(alpha: 0.8);
      canvas.drawCircle(Offset(s.x - s.radius * 0.3, drawY - s.radius * 0.3), s.radius * 0.35, _fill);
    }

    for (final s in _slashes) {
      final f = s.t / 0.16;
      final sweep = s.half * 2 * math.min(1.0, f * 1.6);
      _stroke
        ..color = const Color(0xFFE8E4DA).withValues(alpha: 0.7 * (1 - f))
        ..strokeWidth = 5 * (1 - f * 0.5);
      canvas.drawArc(Rect.fromCircle(center: Offset(s.x, s.y), radius: s.range * 0.85), s.angle - s.half, sweep, false, _stroke);
      _stroke
        ..color = const Color(0xFFE8E4DA).withValues(alpha: 0.3 * (1 - f))
        ..strokeWidth = 12;
      canvas.drawArc(Rect.fromCircle(center: Offset(s.x, s.y), radius: s.range * 0.6), s.angle - s.half, sweep, false, _stroke);
    }
    for (final s in _slashes) {
      canvas.drawOval(Rect.fromCenter(center: Offset(s.x, s.y + ViewConfig.bodyLift), width: s.range * 1.6, height: s.range * 0.6),
          _stroke
            ..color = const Color(0x22000000)
            ..strokeWidth = 1);
    }
    canvas.restore();
    // Fire pools on the ground.
    for (final f in _fires) {
      final fade = math.min(1.0, f.life / 0.8) * math.min(1.0, (f.total - f.life) * 4 + 0.2);
      _fill.color = const Color(0xFF3A1A0A).withValues(alpha: 0.35 * fade);
      canvas.drawOval(Rect.fromCenter(center: Offset(f.x, f.y), width: f.radius * 2, height: f.radius * 1.1), _fill);
      for (var k = 0; k < 9; k++) {
        final a = k * 0.7 + f.life * 0.5;
        final rr = f.radius * (0.25 + (k % 3) * 0.25);
        final px = f.x + math.cos(a) * rr, py = f.y + math.sin(a) * rr * 0.55;
        final flick = 0.6 + 0.4 * math.sin(f.life * 13 + k * 2.1);
        _fill.color = Color.lerp(const Color(0xFFE0582A), const Color(0xFFF2C24A), flick)!.withValues(alpha: 0.7 * fade);
        canvas.drawOval(Rect.fromCenter(center: Offset(px, py - 6 * flick), width: 9, height: 14 * flick + 4), _fill);
      }
    }
    for (final g in _grenades) {
      final t = g.t / g.flight;
      final x = lerpDouble(g.sx, g.ex, t);
      final y = lerpDouble(g.sy, g.ey, t);
      final h = (g.bomblet ? 25 : 50) * math.sin(t * math.pi) + (g.bomblet ? 0 : ViewConfig.bodyLift * (1 - t)) +
          (g.stuckTo != null && t >= 1 ? ViewConfig.bodyLift : 0);
      final color = GrenadeTypeConfig.of(g.type).color;
      _fill.color = const Color(0x66000000);
      canvas.drawCircle(Offset(x, y), g.bomblet ? 3 : 5, _fill);
      if (t >= 1 && !g.bomblet) {
        // Blinking fuse + radius warning.
        final blink = (g.fuse * 14).floor().isEven;
        _stroke
          ..color = color.withValues(alpha: 0.35)
          ..strokeWidth = 2;
        canvas.drawCircle(Offset(x, y), g.radius, _stroke);
        _fill.color = blink ? Palette.red : color;
      } else {
        _fill.color = color;
      }
      final at = Offset(x, y - h);
      if (g.type == GrenadeType.molotov) {
        // Bottle with a burning rag.
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(t * 9);
        _fill.color = const Color(0xFF6B4A2A);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3, -6, 6, 11), const Radius.circular(2)), _fill);
        _fill.color = const Color(0xFFF2A040);
        canvas.drawCircle(const Offset(0, -8), 3, _fill);
        canvas.restore();
      } else {
        canvas.drawCircle(at, g.bomblet ? 3.5 : 6, _fill);
      }
    }
  }
}
