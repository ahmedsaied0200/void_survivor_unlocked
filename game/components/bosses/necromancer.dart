import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../core/config/boss_config.dart';
import '../../../core/config/view_config.dart';
import '../../../core/theme/palette.dart';
import '../../../models/boss_model.dart';
import '../../systems/hazard_system.dart';
import 'boss.dart';
import 'boss_painters.dart';

/// BOSS 5 — commander of the infected: summons wave-appropriate armies,
/// corrupts the ground, drains life over a link and resurrects the fallen.
/// Vulnerable while summoning and channeling.
class Necromancer extends Boss {
  Necromancer({required super.cycle, required super.position, super.random}) : super(def: BossConfig.of(BossType.necromancer));

  double _cast = 0;
  bool _draining = false;
  double _strafe = 1;

  static const Color corruption = Color(0xFF8A4CFF);

  @override
  List<BossMove> buildMoves() => [
        BossMove('Dark Orbs', _darkOrbs, weightByPhase: [2.5, 1.5, 1.2]),
        BossMove('Zombie Army', _zombieArmy, weightByPhase: [2, 1.5, 2]),
        BossMove('Corrupted Ground', _corruptedGround, minPhase: 2, weightByPhase: [0, 2, 2]),
        BossMove('Life Drain', _lifeDrain, minPhase: 2, weightByPhase: [0, 1.6, 1.6]),
        BossMove('Resurrection', _resurrection, minPhase: 3, weightByPhase: [0, 0, 1.2]),
      ];

  @override
  double idleTimeForPhase(int phase) => switch (phase) { 1 => 1.7, 2 => 1.3, _ => 0.9 };

  @override
  void idleMovement(double dt) {
    if (rnd.nextDouble() < dt * 0.3) _strafe = -_strafe;
    kitePlayer(320, 1, strafe: _strafe);
    _cast = math.max(0, _cast - dt * 2);
  }

  Iterable<double> _channel(double seconds) sync* {
    var t = 0.0;
    while (t < seconds) {
      t += dt;
      _cast = (t / seconds).clamp(0, 1);
      yield 0;
    }
  }

  Iterable<double> _darkOrbs() sync* {
    rooted = true;
    final volleys = phase >= 3 ? 2 : 1;
    for (var v = 0; v < volleys; v++) {
      yield* _channel(0.4);
      final base = angleToPlayer();
      for (var i = -1; i <= 1; i++) {
        game.combat.fireOrb(
          x: position.x,
          y: position.y,
          angle: base + i * 0.22,
          speed: 240,
          damage: contactDamage * 0.8,
          color: Palette.accent,
        );
      }
      game.audio.spit();
    }
    _cast = 0;
    yield 0.4;
  }

  Iterable<double> _zombieArmy() sync* {
    rooted = true;
    makeVulnerable(1.6, 1.3);
    telegraphCircle(position.x, position.y, radius * 2.6, 1.4, color: Palette.accent);
    game.audio.summon();
    yield* _channel(1.4);
    final count = BossTuning.armySize + (phase >= 3 ? 2 : 0);
    summon(waveKinds(), count, BossTuning.necroMaxSummons);
    game.effects.ring(position.x, position.y, radius * 4, Palette.accent, life: 0.6);
    _cast = 0;
    yield 0.5;
  }

  Iterable<double> _corruptedGround() sync* {
    rooted = true;
    yield* _channel(0.6);
    final p = game.player.position;
    final n = 4 + phase;
    final w = scaledWindup(1.0);
    for (var i = 0; i < n; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = i == 0 ? 0.0 : 80 + rnd.nextDouble() * 220;
      final x = p.x + math.cos(a) * d, y = p.y + math.sin(a) * d;
      telegraphCircle(x, y, BossTuning.corruptedZoneRadius, w + i * 0.05, color: corruption, onComplete: (t) {
        hitCircle(t.x, t.y, BossTuning.corruptedZoneRadius, contactDamage * 0.6);
        game.hazards.addZone(DamageZone(
          x: t.x,
          y: t.y,
          radius: BossTuning.corruptedZoneRadius,
          dps: 15 * damageScale,
          duration: 5,
          color: corruption,
        ));
      });
    }
    _cast = 0;
    yield 0.5;
  }

  Iterable<double> _lifeDrain() sync* {
    if (distanceToPlayer() > BossTuning.lifeDrainRange) {
      // Close in first so the drain has a chance to connect.
      var t = 0.0;
      while (distanceToPlayer() > BossTuning.lifeDrainRange * 0.85 && t < 2) {
        t += dt;
        chasePlayer(1.3);
        yield 0;
      }
    }
    rooted = true;
    makeVulnerable(BossTuning.lifeDrainDuration, 1.3);
    game.hud.flashMessage('LIFE DRAIN — BREAK RANGE!', color: Palette.accent);
    _draining = true;
    var t = 0.0;
    while (t < BossTuning.lifeDrainDuration) {
      t += dt;
      _cast = 1;
      final p = game.player;
      if (p.isDead || distanceToPlayer() > BossTuning.lifeDrainRange) {
        // Interrupted by moving out of range.
        game.effects.sparkle(position.x, position.y, Palette.accent, amount: 12, force: 120);
        break;
      }
      final dmg = BossTuning.lifeDrainDps * damageScale * dt;
      final dealt = p.takeDamage(dmg, ignoreInvulnerability: true);
      health = math.min(maxHealth, health + dealt * 0.5);
      faceTowards(angleToPlayer(), 4);
      yield 0;
    }
    _draining = false;
    _cast = 0;
    yield 0.6;
  }

  Iterable<double> _resurrection() sync* {
    // The game only records basic (non-hybrid, non-boss) deaths here.
    final dead = game.recentDeaths.toList();
    if (dead.isEmpty) {
      yield* _zombieArmy();
      return;
    }
    rooted = true;
    makeVulnerable(1.8, 1.3);
    game.hud.flashMessage('THE DEAD RISE', color: Palette.accent);
    final picks = dead.reversed.take(BossTuning.resurrectMax).toList();
    for (final d in picks) {
      telegraphCircle(d.$2, d.$3, 34, 1.5, color: Palette.accent);
    }
    yield* _channel(1.5);
    for (final d in picks) {
      game.spawner.spawnSummon(d.$1, d.$2, d.$3);
      game.effects.sparkle(d.$2, d.$3, Palette.accent, amount: 10, force: 70);
    }
    game.recentDeaths.clear();
    _cast = 0;
    yield 0.6;
  }

  // --------------------------------------------------------------- visual

  final Paint _link = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  double get bodyHeight => radius * 3.3;

  @override
  void renderBody(Canvas c, double h) => BossPainters.necromancer(c, ink, frame, cast: _cast, draining: _draining);

  /// Drain link from the hand to the player's chest (feet-relative canvas).
  @override
  void paintExtras(Canvas canvas) {
    if (!_draining || dead) return;
    final from = Offset(0, -bodyHeight * 0.55);
    final pp = game.player.position;
    final to = Offset(pp.x - position.x, pp.y - position.y - ViewConfig.bodyLift);
    final path = Path()..moveTo(from.dx, from.dy);
    const segs = 10;
    final n = Vector2(-(to.dy - from.dy), to.dx - from.dx)..normalize();
    for (var i = 1; i <= segs; i++) {
      final t = i / segs;
      final wob = math.sin(time * 20 + i * 1.7) * 8 * (1 - (t - 0.5).abs() * 2);
      path.lineTo(from.dx + (to.dx - from.dx) * t + n.x * wob, from.dy + (to.dy - from.dy) * t + n.y * wob);
    }
    _link
      ..color = Palette.accent.withValues(alpha: 0.35)
      ..strokeWidth = 10;
    canvas.drawPath(path, _link);
    _link
      ..color = Palette.white.withValues(alpha: 0.9)
      ..strokeWidth = 2.5;
    canvas.drawPath(path, _link);
  }
}
