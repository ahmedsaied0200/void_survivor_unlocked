import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../core/config/dog_config.dart';
import '../../../core/config/game_config.dart';
import '../../../core/theme/palette.dart';
import '../../game_events.dart';
import '../../render/depth_layer.dart';
import '../../render/ink.dart';
import '../../void_survivor_game.dart';
import '../enemies/hostile.dart';
import 'dog_painter.dart';

enum DogState { follow, attack, fetch, down }

/// The K9 companion: hunts infected near the player, fetches drops when
/// things are calm, and goes down for a few seconds if it takes too much.
class Dog extends PositionComponent with HasGameReference<VoidSurvivorGame>, DepthSprite {
  Dog(this.stats)
      : health = stats.maxHealth,
        super(priority: 39);

  final DogStats stats;
  double health;
  DogState state = DogState.follow;
  Hostile? target;

  double _biteCooldown = 0;
  double _bite = 0;
  double _downTimer = 0;
  double _retarget = 0;
  double _time = 0;
  double _walk = 0;
  double _speedNow = 0;
  double _hurt = 0;
  double faceDir = 1;

  /// Bites landed and kills made this run (for tests and stats).
  int bites = 0;
  int kills = 0;

  static const double radius = 12;
  final Ink _ink = Ink();
  final DogFrame _frame = DogFrame();

  bool get isDown => state == DogState.down;

  /// Walk cycle phase (tests check it stays a real number).
  double get walkPhase => _walk;
  double get healthFraction => (health / stats.maxHealth).clamp(0, 1);

  @override
  double get depthX => position.x;
  @override
  double get depthY => position.y;
  @override
  double get spriteHeight => DogPainter.height * 1.6;

  @override
  void update(double dt) {
    // A zero-length frame (first frame after a pause) would divide by zero.
    if (dt <= 0) return;
    _time += dt;
    _bite = math.max(0, _bite - dt * 5);
    _hurt = math.max(0, _hurt - dt * 5);
    _biteCooldown = math.max(0, _biteCooldown - dt);
    final player = game.player;

    if (state == DogState.down) {
      _speedNow = 0;
      _downTimer -= dt;
      if (_downTimer <= 0) {
        state = DogState.follow;
        health = stats.maxHealth * DogConfig.reviveHealth;
        game.effects.ring(position.x, position.y, 30, Palette.toxin, life: 0.4);
      }
      return;
    }
    if (player.isDead || game.isRunOver) {
      _speedNow = 0;
      return;
    }

    _retarget -= dt;
    if (_retarget <= 0 || !(target?.targetable ?? false)) {
      _retarget = 0.2;
      target = _pickTarget();
    }

    final p = player.position;
    Vector2 goal;
    var speed = stats.speed;
    final t = target;
    if (position.distanceTo(p) > DogConfig.leash) {
      target = null;
      state = DogState.follow;
      goal = p;
    } else if (t != null) {
      state = DogState.attack;
      goal = t.position;
      final reach = radius + t.radius + DogConfig.biteReach;
      if (position.distanceTo(t.position) <= reach) {
        speed = 0;
        if (_biteCooldown <= 0) _doBite(t);
      }
    } else {
      final drop = game.pickups.nearest(p.x, p.y, DogConfig.fetchRange);
      if (drop != null) {
        state = DogState.fetch;
        goal = drop;
        game.pickups.collectAt(position.x, position.y, radius + 14);
      } else {
        state = DogState.follow;
        // Trot beside and slightly behind the player.
        final side = math.cos(player.aimAngle) >= 0 ? -1.0 : 1.0;
        goal = Vector2(p.x + side * 38, p.y + 14);
        final d = position.distanceTo(goal);
        speed = d < 20 ? 0 : math.min(stats.speed, player.stats.speed * 1.15 + d);
      }
    }

    final dx = goal.x - position.x, dy = goal.y - position.y;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d > 1 && speed > 0) {
      final step = math.min(d, speed * dt);
      position.x += dx / d * step;
      position.y += dy / d * step;
      _speedNow = dt > 0 ? step / dt : 0;
      if (dx.abs() > 2) faceDir = dx > 0 ? 1 : -1;
    } else {
      _speedNow = 0;
      if (t != null && (t.position.x - position.x).abs() > 2) faceDir = t.position.x > position.x ? 1 : -1;
    }
    game.obstacles?.pushOut(position, radius);
    position.x = position.x.clamp(WorldConfig.wallInset + radius, WorldConfig.width - WorldConfig.wallInset - radius);
    position.y = position.y.clamp(WorldConfig.wallInset + radius, WorldConfig.height - WorldConfig.wallInset - radius);
    _walk += _speedNow * dt / 18;
    // Never let a bad number stick: it would hide the dog for good.
    if (!_walk.isFinite) _walk = 0;
    if (!_speedNow.isFinite) _speedNow = 0;

    _takeContactDamage(dt);
  }

  Hostile? _pickTarget() {
    final p = game.player.position;
    Hostile? best;
    var bestD = double.infinity;
    for (final h in game.grid.query(p.x, p.y, DogConfig.aggroRange)) {
      if (!h.targetable || h.isDecoy) continue;
      if (h.position.distanceTo(p) > DogConfig.aggroRange) continue;
      final d = h.position.distanceTo(position);
      if (d < bestD) {
        bestD = d;
        best = h;
      }
    }
    return best;
  }

  void _doBite(Hostile t) {
    _biteCooldown = DogConfig.biteCooldown;
    _bite = 1;
    bites++;
    final dmg = stats.biteDamage * game.mods.damageMul * game.mods.playerDamageMul * game.mods.classDamageMul;
    t.applyDamage(dmg, via: DamageVia.companion, knock: 70, from: position);
    if (t.dead) kills++;
    game.effects.blood(t.position.x, t.hitY + 10, const Color(0xFF6E120E), amount: 3, force: 110);
    game.audio.enemyHit();
  }

  void _takeContactDamage(double dt) {
    var dps = 0.0;
    for (final h in game.grid.query(position.x, position.y, radius + 40)) {
      if (h.dead || h.isDecoy) continue;
      if (h.position.distanceTo(position) > radius + h.radius + 2) continue;
      dps += h.isBoss ? DogConfig.bossContactDps : DogConfig.contactDps;
    }
    if (dps <= 0) return;
    health -= dps * game.waveDamageMultiplier * dt;
    _hurt = 0.6;
    if (health <= 0) {
      health = 0;
      state = DogState.down;
      target = null;
      _downTimer = DogConfig.downSeconds;
      game.hud.flashMessage('K9 DOWN', color: Palette.amber);
    }
  }

  @override
  void render(Canvas canvas) {}

  @override
  void paintSprite(Canvas canvas) {
    canvas.save();
    canvas.translate(position.x, position.y);
    if (isDown) {
      // Recovery ring fills up while it is out.
      final t = 1 - _downTimer / DogConfig.downSeconds;
      final r = Rect.fromCenter(center: Offset.zero, width: 42, height: 18);
      canvas.drawArc(r, -math.pi / 2, math.pi * 2 * t, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Palette.toxin.withValues(alpha: 0.8));
    }
    canvas.save();
    canvas.scale(faceDir, 1);
    _ink.reset(flash: _hurt * 0.6);
    _frame
      ..walk = _walk
      ..stride = (_speedNow / stats.speed).clamp(0.0, 1.0)
      ..bite = _bite
      ..down = isDown ? 1 : 0
      ..time = _time;
    DogPainter.paint(canvas, _ink, _frame);
    canvas.restore();
    if (!isDown && health < stats.maxHealth) {
      const w = 26.0;
      final y = -spriteHeight;
      canvas.drawRect(Rect.fromLTWH(-w / 2, y, w, 3), Paint()..color = const Color(0xAA000000));
      canvas.drawRect(Rect.fromLTWH(-w / 2, y, w * healthFraction, 3), Paint()..color = Palette.health);
    }
    canvas.restore();
  }
}
