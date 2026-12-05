import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/boss_config.dart';
import '../../../core/config/game_config.dart';
import '../../../core/theme/palette.dart';
import '../../../models/boss_model.dart';
import '../../systems/hazard_system.dart';
import 'boss.dart';
import 'boss_painters.dart';

/// BOSS 3 — armored tank. Ground quakes the player must leave, armor rush
/// charges with poor turning, and a temporary damage-reducing shield.
class Colossus extends Boss {
  Colossus({required super.cycle, required super.position, super.random}) : super(def: BossConfig.of(BossType.colossus));

  double _raise = 0;
  double _crouch = 0;
  double _shield = 0;

  @override
  List<BossMove> buildMoves() => [
        BossMove('Pummel', _pummel, weightByPhase: [2, 1.5, 1]),
        BossMove('Ground Quake', _groundQuake, weightByPhase: [2, 2, 2.5]),
        BossMove('Armor Rush', _armorRush, weightByPhase: [1.2, 1.5, 2.2]),
        BossMove('Armor Shield', _armorShield, minPhase: 2, weightByPhase: [0, 1.4, 1.4]),
      ];

  @override
  double idleTimeForPhase(int phase) => switch (phase) { 1 => 1.9, 2 => 1.3, _ => 0.8 };

  @override
  void onPhaseChanged(int newPhase) {
    if (newPhase == 2) game.hud.flashMessage('ARMOR HARDENING', color: Palette.amber);
  }

  @override
  void idleMovement(double dt) {
    chasePlayer(1);
    _raise = math.max(0, _raise - dt * 3);
    _crouch = math.max(0, _crouch - dt * 3);
  }

  @override
  void tick(double dt) {
    if (_shield > 0) {
      _shield -= dt;
      armorMultiplier = 1 - BossTuning.armorShieldReduction;
      if (_shield <= 0) {
        armorMultiplier = 1;
        game.effects.sparkle(position.x, position.y, Palette.amber, amount: 16, force: 200);
      }
    }
    super.tick(dt);
  }

  Iterable<double> _pummel() sync* {
    // Basic melee: only when close, otherwise lumber closer first.
    var t = 0.0;
    while (distanceToPlayer() > radius + 90 && t < 2.5) {
      t += dt;
      chasePlayer(1.2);
      yield 0;
    }
    rooted = true;
    final a = angleToPlayer();
    facing = a;
    final x = position.x + math.cos(a) * (radius + 30), y = position.y + math.sin(a) * (radius + 30);
    final w = scaledWindup(0.6);
    telegraphCircle(x, y, 80, w);
    yield w;
    game.effects.explosion(x, y, 40, color: Palette.amber);
    game.cameraRig.shake(0.25);
    hitCircle(x, y, 80, contactDamage);
    yield phase >= 3 ? 0.5 : 0.8;
  }

  Iterable<double> _groundQuake() sync* {
    rooted = true;
    final w = scaledWindup(BossTuning.quakeWindup);
    final r = BossTuning.quakeRadius * (phase >= 3 ? 1.25 : 1);
    final x = position.x, y = position.y;
    telegraphCircle(x, y, r, w);
    var t = 0.0;
    while (t < w) {
      t += dt;
      _raise = (t / w).clamp(0, 1);
      yield 0;
    }
    _raise = 0;
    game.effects.explosion(x, y, r * 0.5, color: Palette.amber);
    game.effects.ring(x, y, r, Palette.amber, life: 0.4);
    game.cameraRig.shake(0.7);
    game.audio.bossAttack();
    hitCircle(x, y, r, contactDamage * 1.3);
    game.hazards.addRing(ShockRing(
      x: x,
      y: y,
      maxRadius: r * (phase >= 3 ? 2.2 : 1.6),
      speed: 330,
      damage: contactDamage * 0.6,
      color: Palette.amber,
      radius: r * 0.9,
    ));
    // Weakness: slow recovery after quaking (reduced in phase 3).
    final rec = phase >= 3 ? 0.8 : 1.4;
    makeVulnerable(rec, 1.2);
    yield rec;
  }

  Iterable<double> _armorRush() sync* {
    rooted = true;
    var a = angleToPlayer();
    final w = scaledWindup(0.8);
    final speed = BossTuning.armorRushSpeed * speedScale * (phase >= 3 ? 1.2 : 1);
    const dur = 1.0;
    final tele = telegraphLine(position.x, position.y, a, speed * dur, radius * 1.7, w);
    var t = 0.0;
    while (t < w) {
      t += dt;
      // Limited turning even during the windup.
      a = a + ((angleToPlayer() - a + math.pi) % (2 * math.pi) - math.pi).clamp(-1.2 * dt, 1.2 * dt);
      tele
        ..angle = a
        ..x = position.x
        ..y = position.y;
      facing = a;
      _crouch = (t / w).clamp(0, 1);
      yield 0;
    }
    game.audio.bossAttack();
    t = 0;
    var hit = false;
    while (t < dur) {
      t += dt;
      position.x += math.cos(a) * speed * dt;
      position.y += math.sin(a) * speed * dt;
      if (!hit && hitCircle(position.x, position.y, radius, contactDamage * 1.6)) {
        hit = true;
        game.cameraRig.shake(0.5);
      }
      if (position.x <= radius + WorldConfig.wallInset + 2 || position.y <= radius + WorldConfig.wallInset + 2 ||
          position.x >= WorldConfig.width - radius - WorldConfig.wallInset - 2 || position.y >= WorldConfig.height - radius - WorldConfig.wallInset - 2) {
        game.cameraRig.shake(0.6);
        break;
      }
      yield 0;
    }
    _crouch = 0;
    final rec = phase >= 3 ? 0.6 : 1.1;
    makeVulnerable(rec, 1.25);
    yield rec;
  }

  Iterable<double> _armorShield() sync* {
    rooted = true;
    _crouch = 1;
    game.effects.ring(position.x, position.y, radius * 2, Palette.amber, life: 0.5);
    game.hud.flashMessage('ARMOR SHIELD', color: Palette.amber);
    yield 0.5;
    _crouch = 0;
    _shield = BossTuning.armorShieldDuration;
    rooted = false;
    // Keeps advancing while shielded.
    var t = 0.0;
    while (t < 1.2) {
      t += dt;
      chasePlayer(0.9);
      yield 0;
    }
  }

  // --------------------------------------------------------------- visual

  @override
  void renderBody(Canvas c, double h) => BossPainters.colossus(c, ink, frame, raise: _raise, crouch: _crouch, shield: _shield);
}
