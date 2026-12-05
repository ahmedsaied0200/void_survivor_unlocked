import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/boss_config.dart';
import '../../../core/config/game_config.dart';
import '../../../core/theme/palette.dart';
import '../../../models/boss_model.dart';
import '../../systems/hazard_system.dart';
import 'boss.dart';
import 'boss_painters.dart';

/// BOSS 1 — massive mutation. Heavy smashes with long recovery windows,
/// a double smash from phase 2, and an increasingly frequent rage charge.
class Abomination extends Boss {
  Abomination({required super.cycle, required super.position, super.random}) : super(def: BossConfig.of(BossType.abomination));

  double _armRaise = 0; // 0..1 right arm raised
  double _bothRaise = 0;
  double _chargeLean = 0;

  @override
  List<BossMove> buildMoves() => [
        BossMove('Heavy Smash', _heavySmash, weightByPhase: [3, 2, 1.5]),
        BossMove('Double Smash', _doubleSmash, minPhase: 2, weightByPhase: [0, 2, 2]),
        BossMove('Rage Charge', _rageCharge, weightByPhase: [1, 1.2, 3]),
      ];

  @override
  double idleTimeForPhase(int phase) => switch (phase) { 1 => 1.8, 2 => 1.2, _ => 0.8 };

  @override
  void idleMovement(double dt) {
    chasePlayer(phase >= 3 ? 1.25 : 1);
    _armRaise = math.max(0, _armRaise - dt * 3);
    _bothRaise = math.max(0, _bothRaise - dt * 3);
    _chargeLean = math.max(0, _chargeLean - dt * 3);
  }

  void _smashAt(double x, double y, double radius, double dmgMul) {
    game.effects.explosion(x, y, radius * 0.5, color: def.accent);
    game.effects.ring(x, y, radius, Palette.amber, life: 0.3);
    game.cameraRig.shake(0.45);
    game.audio.bossAttack();
    hitCircle(x, y, radius, contactDamage * dmgMul);
    // Short shockwave.
    game.hazards.addRing(ShockRing(
      x: x,
      y: y,
      maxRadius: radius + 90 + (cycle >= 1 ? 120 : 0),
      speed: 380,
      damage: contactDamage * 0.5,
      color: def.accent,
      radius: radius * 0.8,
    ));
  }

  Iterable<double> _heavySmash() sync* {
    rooted = true;
    final a = angleToPlayer();
    facing = a;
    final x = position.x + math.cos(a) * (radius + 40);
    final y = position.y + math.sin(a) * (radius + 40);
    final w = scaledWindup(BossTuning.smashWindup);
    telegraphCircle(x, y, BossTuning.smashRadius, w);
    var t = 0.0;
    while (t < w) {
      t += dt;
      _armRaise = (t / w).clamp(0, 1);
      yield 0;
    }
    _armRaise = 0;
    _smashAt(x, y, BossTuning.smashRadius, BossTuning.smashDamage);
    // Weakness: long recovery.
    makeVulnerable(BossTuning.smashRecovery, 1.25);
    yield BossTuning.smashRecovery * (phase >= 3 ? 0.7 : 1);
  }

  Iterable<double> _doubleSmash() sync* {
    rooted = true;
    final w = scaledWindup(BossTuning.smashWindup * 0.8);
    // First smash in front, second wider centered on the player.
    final a = angleToPlayer();
    facing = a;
    final x1 = position.x + math.cos(a) * (radius + 40);
    final y1 = position.y + math.sin(a) * (radius + 40);
    telegraphCircle(x1, y1, BossTuning.smashRadius, w);
    var t = 0.0;
    while (t < w) {
      t += dt;
      _armRaise = (t / w).clamp(0, 1);
      yield 0;
    }
    _armRaise = 0;
    _smashAt(x1, y1, BossTuning.smashRadius, BossTuning.smashDamage);
    final p = game.player.position;
    final x2 = p.x, y2 = p.y;
    final w2 = scaledWindup(0.75);
    telegraphCircle(x2, y2, BossTuning.doubleSmashSecondRadius, w2);
    t = 0;
    while (t < w2) {
      t += dt;
      _bothRaise = (t / w2).clamp(0, 1);
      faceTowards(math.atan2(y2 - position.y, x2 - position.x), 3);
      yield 0;
    }
    _bothRaise = 0;
    _smashAt(x2, y2, BossTuning.doubleSmashSecondRadius, BossTuning.smashDamage * 1.1);
    makeVulnerable(BossTuning.smashRecovery, 1.25);
    yield BossTuning.smashRecovery;
  }

  Iterable<double> _rageCharge() sync* {
    rooted = true;
    var a = angleToPlayer();
    final w = scaledWindup(BossTuning.rageChargeWindup);
    final len = BossTuning.rageChargeSpeed * BossTuning.rageChargeDuration;
    final tele = telegraphLine(position.x, position.y, a, len, radius * 1.8, w);
    var t = 0.0;
    while (t < w) {
      t += dt;
      a = angleToPlayer();
      tele.angle = a;
      tele.x = position.x;
      tele.y = position.y;
      facing = a;
      _chargeLean = (t / w).clamp(0, 1);
      yield 0;
    }
    game.audio.bossAttack();
    t = 0;
    var hit = false;
    final speed = BossTuning.rageChargeSpeed * speedScale * (phase >= 3 ? 1.15 : 1);
    while (t < BossTuning.rageChargeDuration) {
      t += dt;
      position.x += math.cos(a) * speed * dt;
      position.y += math.sin(a) * speed * dt;
      if (!hit && hitCircle(position.x, position.y, radius, contactDamage * 1.5)) {
        hit = true;
        game.cameraRig.shake(0.4);
      }
      if (t % 0.05 < dt) game.effects.blood(position.x, position.y, def.color, amount: 2, force: 80);
      // Stop at arena boundary.
      if (position.x <= radius + WorldConfig.wallInset + 2 || position.y <= radius + WorldConfig.wallInset + 2 ||
          position.x >= WorldConfig.width - radius - WorldConfig.wallInset - 2 || position.y >= WorldConfig.height - radius - WorldConfig.wallInset - 2) {
        game.cameraRig.shake(0.5);
        game.effects.explosion(position.x, position.y, radius, color: def.accent);
        makeVulnerable(1.6, 1.35); // dazed after slamming into the wall
        _chargeLean = 0;
        yield 1.6;
        return;
      }
      yield 0;
    }
    _chargeLean = 0;
    makeVulnerable(0.9, 1.2);
    yield 0.9;
  }

  // --------------------------------------------------------------- visual

  @override
  void renderBody(Canvas c, double h) => BossPainters.abomination(c, ink, frame,
      armRaise: _armRaise, bothRaise: _bothRaise, chargeLean: _chargeLean);
}
