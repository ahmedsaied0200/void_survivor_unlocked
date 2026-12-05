import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;

import '../../../core/config/class_config.dart';
import '../../../core/config/view_config.dart';
import '../../game_events.dart';
import '../../render/depth_layer.dart';
import '../../render/ink.dart';
import '../../void_survivor_game.dart';
import '../enemies/hostile.dart';

/// Engineer kit: drops an auto-turret next to the player on a cooldown.
class TurretDeployer extends Component with HasGameReference<VoidSurvivorGame> {
  double _cooldown = TurretConfig.firstDelay;

  /// Turrets deployed this run (for tests).
  int deployed = 0;
  Turret? active;

  /// 0..1 how ready the next turret is (for the HUD).
  double get readiness => 1 - (_cooldown / TurretConfig.cooldown).clamp(0.0, 1.0);

  @override
  void update(double dt) {
    if (game.isRunOver || game.player.isDead) return;
    if (active != null && active!.isRemoved) active = null;
    // The cooldown runs while a turret is up, so one comes every
    // [TurretConfig.cooldown] seconds as the class card says.
    _cooldown -= dt;
    if (_cooldown > 0 || active != null) return;
    _cooldown = TurretConfig.cooldown;
    deployed++;
    final p = game.player.position;
    final side = math.cos(game.player.aimAngle) >= 0 ? -1.0 : 1.0;
    final t = Turret(wave: game.waves.wave)..position = Vector2(p.x + side * 34, p.y + 10);
    active = t;
    game.world.add(t);
    game.effects.ring(t.position.x, t.position.y, 40, TurretConfig.color, life: 0.4);
    game.audio.pickup();
  }
}

/// A small sentry gun that shoots the nearest infected in range, then
/// powers down after [TurretConfig.life] seconds.
class Turret extends PositionComponent with HasGameReference<VoidSurvivorGame>, DepthSprite {
  Turret({required int wave}) : damage = TurretConfig.baseDamage * (1 + TurretConfig.damagePerWave * (wave - 1));

  final double damage;
  double life = TurretConfig.life;
  double _fire = 0.3;
  double _aim = 0;
  double _flash = 0;
  double _deploy = 0;
  Hostile? _target;
  final Vector2 _hit = Vector2.zero();

  /// Shots fired (for tests).
  int shots = 0;

  static final Ink _ink = Ink();
  static const double _h = 26;

  @override
  double get depthX => position.x;
  @override
  double get depthY => position.y;
  @override
  double get spriteHeight => _h * 1.4;

  @override
  void update(double dt) {
    _deploy = math.min(1, _deploy + dt * 3);
    _flash = math.max(0, _flash - dt * 10);
    life -= dt;
    if (life <= 0) {
      game.effects.sparkle(position.x, position.y - _h * 0.6, TurretConfig.color, amount: 10);
      removeFromParent();
      return;
    }
    if (_deploy < 1) return;
    if (!_valid(_target)) _target = _nearest();
    final t = _target;
    if (t == null) return;
    final want = math.atan2(t.position.y - position.y, t.position.x - position.x);
    _aim = want;
    _fire -= dt;
    if (_fire > 0) return;
    _fire = TurretConfig.fireInterval;
    shots++;
    _flash = 1;
    _hit.setFrom(t.position);
    t.applyDamage(damage * game.mods.damageMul, via: DamageVia.turret, knock: 25, from: position);
    game.effects.impact(t.position.x, t.position.y - ViewConfig.bodyLift, want + math.pi, TurretConfig.color);
    game.audio.turret();
  }

  bool _valid(Hostile? h) {
    if (h == null || !h.targetable || h.isDecoy) return false;
    final r = TurretConfig.range + h.radius;
    return h.position.distanceToSquared(position) <= r * r;
  }

  Hostile? _nearest() {
    Hostile? best;
    var bestD = double.infinity;
    final obs = game.obstacles;
    for (final h in game.grid.query(position.x, position.y, TurretConfig.range)) {
      if (!_valid(h)) continue;
      final d = h.position.distanceToSquared(position);
      if (d >= bestD) continue;
      if (obs != null && obs.blocksSight(position.x, position.y, h.position.x, h.position.y)) continue;
      bestD = d;
      best = h;
    }
    return best;
  }

  @override
  void paintSprite(Canvas c) {
    c.save();
    c.translate(position.x, position.y);
    final fade = life < 1.5 ? (0.5 + 0.5 * math.sin(life * 20).abs()) : 1.0;
    _ink.alpha = fade;
    final up = Curves.easeOutBack.transform(_deploy);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 34, height: 11), _ink.f(const Color(0x66000000)));
    // Tripod legs.
    for (final dx in [-12.0, 0.0, 12.0]) {
      c.drawLine(Offset(0, -_h * 0.45 * up), Offset(dx, dx == 0 ? 3 : 0), _ink.s(const Color(0xFF3A3C40), 2.6));
    }
    // Body box.
    final body = Rect.fromCenter(center: Offset(0, -_h * 0.62 * up), width: 18, height: 12);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(3)), _ink.f(const Color(0xFF4A4E44)));
    c.drawRect(Rect.fromLTWH(body.left, body.top, body.width, 3), _ink.f(TurretConfig.color));
    // Barrel aimed at the target (squashed for the 3/4 view).
    final dir = Offset(math.cos(_aim), math.sin(_aim) * 0.55);
    final pivot = body.center + const Offset(0, -2);
    final tip = pivot + dir * 18;
    c.drawLine(pivot, tip, _ink.s(const Color(0xFF1E2022), 4));
    if (_flash > 0) {
      c.drawCircle(tip, 5 * _flash, _ink.g(const Color(0xFFFFE08A), _flash));
      // Tracer to the target.
      final to = Offset(_hit.x - position.x, _hit.y - position.y - ViewConfig.bodyLift);
      c.drawLine(tip, to, _ink.s(const Color(0xFFFFE08A), 1.4, 0.7 * _flash));
    }
    // Life bar.
    final f = (life / TurretConfig.life).clamp(0.0, 1.0);
    c.drawRect(Rect.fromLTWH(-12, -_h * 1.15, 24, 3), _ink.f(const Color(0x88000000)));
    c.drawRect(Rect.fromLTWH(-12, -_h * 1.15, 24 * f, 3), _ink.f(TurretConfig.color));
    _ink.alpha = 1;
    c.restore();
  }
}
