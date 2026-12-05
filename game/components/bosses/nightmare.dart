import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../core/config/boss_config.dart';
import '../../../core/config/game_config.dart';
import '../../../core/config/view_config.dart';
import '../../../core/utils/math_utils.dart';
import '../../../models/boss_model.dart';
import '../../render/ink.dart';
import '../enemies/hostile.dart';
import 'boss.dart';
import 'boss_painters.dart';

/// BOSS 4 — extreme speed and ambush. Shadow dashes, multi-dash chains and
/// shadow clones. Short vulnerability windows after every dash.
class Nightmare extends Boss {
  Nightmare({required super.cycle, required super.position, super.random}) : super(def: BossConfig.of(BossType.nightmare));

  double _orbitDir = 1;
  double _slash = 0;
  final List<ShadowClone> _clones = [];

  @override
  List<BossMove> buildMoves() => [
        BossMove('Shadow Dash', _shadowDash, weightByPhase: [3, 1.5, 1.2]),
        BossMove('Multi-Dash', _multiDash, minPhase: 2, weightByPhase: [0, 2.5, 2]),
        BossMove('Shadow Clones', _shadowClones, minPhase: 3, weightByPhase: [0, 0, 2]),
      ];

  @override
  double idleTimeForPhase(int phase) => switch (phase) { 1 => 1.5, 2 => 1.1, _ => 0.8 };

  @override
  void idleMovement(double dt) {
    if (rnd.nextDouble() < dt * 0.4) _orbitDir = -_orbitDir;
    kitePlayer(230, 1, strafe: _orbitDir);
    visibility += (1 - visibility) * smoothFactor(8, dt);
    _slash = math.max(0, _slash - dt * 4);
  }

  @override
  void onDeath({required bool silent}) {
    for (final c in _clones) {
      if (!c.dead) c.kill(silent: true);
    }
    super.onDeath(silent: silent);
  }

  Iterable<double> _fadeOut() sync* {
    var t = 0.0;
    while (t < 0.3) {
      t += dt;
      visibility = 1 - t / 0.3;
      yield 0;
    }
    visibility = 0;
  }

  Iterable<double> _shadowDash() sync* {
    rooted = true;
    game.effects.sparkle(position.x, position.y, def.accent, amount: 10, force: 80);
    yield* _fadeOut();
    // Reappear behind the player.
    final p = game.player;
    final behind = p.aimAngle + math.pi + (rnd.nextDouble() - 0.5) * 1.2;
    position.setValues(
      (p.position.x + math.cos(behind) * 85).clamp(radius, WorldConfig.width - radius),
      (p.position.y + math.sin(behind) * 85).clamp(radius, WorldConfig.height - radius),
    );
    facing = angleToPlayer();
    final w = scaledWindup(BossTuning.shadowDashWindup);
    final x = position.x + math.cos(facing) * 40, y = position.y + math.sin(facing) * 40;
    telegraphCircle(x, y, 85, w, color: def.accent);
    var t = 0.0;
    while (t < w) {
      t += dt;
      visibility = (t / w).clamp(0.0, 1.0);
      yield 0;
    }
    visibility = 1;
    _slash = 1;
    game.audio.bossAttack();
    game.effects.impact(x, y - ViewConfig.bodyLift, facing, def.accent);
    hitCircle(x, y, 85, contactDamage * 1.2);
    makeVulnerable(BossTuning.vulnerabilityWindow, BossTuning.vulnerableDamageBonus);
    yield BossTuning.vulnerabilityWindow;
  }

  Iterable<double> _multiDash() sync* {
    rooted = true;
    final count = BossTuning.multiDashCount + (phase >= 3 ? 1 : 0) + cycle;
    for (var i = 0; i < count; i++) {
      final a = angleToPlayer();
      final len = math.min(520.0, distanceToPlayer() + 160);
      final w = scaledWindup(0.5);
      telegraphLine(position.x, position.y, a, len, radius * 1.6, w, color: def.accent);
      facing = a;
      yield w;
      var travelled = 0.0;
      var hit = false;
      final speed = BossTuning.multiDashSpeed * speedScale;
      while (travelled < len) {
        final step = speed * dt;
        travelled += step;
        position.x += math.cos(a) * step;
        position.y += math.sin(a) * step;
        if (rnd.nextDouble() < 0.6) game.effects.sparkle(position.x, position.y, def.accent, amount: 1, force: 30);
        if (!hit && hitCircle(position.x, position.y, radius, contactDamage)) hit = true;
        yield 0;
      }
      yield 0.15;
    }
    makeVulnerable(BossTuning.vulnerabilityWindow * 1.3, BossTuning.vulnerableDamageBonus);
    yield BossTuning.vulnerabilityWindow * 1.3;
  }

  Iterable<double> _shadowClones() sync* {
    rooted = true;
    yield* _fadeOut();
    _clones.removeWhere((c) => c.dead);
    final p = game.player.position;
    final int n = BossTuning.cloneCount + math.min<int>(2, cycle);
    final realSlot = rnd.nextInt(n + 1);
    final base = rnd.nextDouble() * math.pi * 2;
    for (var i = 0; i <= n; i++) {
      final a = base + i * math.pi * 2 / (n + 1);
      final pos = Vector2(
        (p.x + math.cos(a) * 260).clamp(radius, WorldConfig.width - radius),
        (p.y + math.sin(a) * 260).clamp(radius, WorldConfig.height - radius),
      );
      if (i == realSlot) {
        position.setFrom(pos);
      } else {
        final c = ShadowClone(owner: this, position: pos);
        _clones.add(c);
        game.addHostile(c);
      }
      game.effects.sparkle(pos.x, pos.y, def.accent, amount: 8, force: 90);
    }
    var t = 0.0;
    while (t < 0.4) {
      t += dt;
      visibility = t / 0.4;
      yield 0;
    }
    visibility = 1;
    rooted = false;
    // The real one keeps attacking with faster dashes while clones roam.
    yield* _shadowDash();
  }

  @override
  double get bodyHeight => radius * 3.6;

  @override
  void renderBody(Canvas c, double h) => BossPainters.nightmare(c, ink, frame, slash: _slash, real: true);
}

/// Temporary visual copy of the Nightmare. One hit destroys it; it never
/// grants rewards and does not cast a shadow (the real boss does).
class ShadowClone extends Hostile {
  ShadowClone({required this.owner, required Vector2 position})
      : super(maxHealth: 1, radius: owner.radius, position: position, priority: 34);

  final Nightmare owner;
  double _life = 0;
  double _contact = 0;
  double _time = 0;
  double _facing = 0;

  @override
  bool get isDecoy => true;
  @override
  int get coinReward => 0;
  @override
  int get xpReward => 0;

  @override
  void onDeath({required bool silent}) {
    game.effects.sparkle(position.x, position.y, owner.def.accent, amount: 14, force: 140);
  }

  @override
  void tick(double dt) {
    _time += dt;
    _life += dt;
    _contact = math.max(0, _contact - dt);
    if (_life >= BossTuning.cloneDuration || owner.dead) {
      kill(silent: true);
      return;
    }
    // Clones prowl around the player, mimicking the real boss.
    final a = angleToPlayer();
    final d = distanceToPlayer();
    final dir = d > 160 ? a : a + math.pi / 2;
    position.x += math.cos(dir) * owner.moveSpeed * 0.8 * dt;
    position.y += math.sin(dir) * owner.moveSpeed * 0.8 * dt;
    _facing = rotateTowards(_facing, a, 5 * dt);
    if (_contact <= 0 && d < radius + game.player.radius) {
      game.player.takeDamage(owner.contactDamage * 0.3);
      _contact = 1;
    }
  }

  final Ink _ink = Ink();
  final BossFrame _frame = BossFrame();
  double _faceDir = 1;
  double _walk = 0;

  @override
  double get spriteHeight => owner.bodyHeight;

  @override
  void paintSprite(Canvas canvas) {
    final fadeIn = math.min(1.0, _life * 3);
    final fadeOut = math.min(1.0, (BossTuning.cloneDuration - _life) * 2);
    final deathFade = dead ? 1 - (deathTimer / deathDuration).clamp(0.0, 1.0) : 1.0;
    final a = (fadeIn * fadeOut * deathFade).clamp(0.0, 1.0);
    if (a <= 0.01) return;
    final c = math.cos(_facing);
    if (c > 0.2) {
      _faceDir = 1;
    } else if (c < -0.2) {
      _faceDir = -1;
    }
    _walk += 0.12;
    _frame
      ..height = owner.bodyHeight
      ..time = _time
      ..walk = _walk
      ..stride = 0.8
      ..accent = owner.def.accent;
    canvas.save();
    canvas.translate(position.x, position.y);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: radius * 2.2, height: radius * 0.8),
        Paint()..color = Color.fromRGBO(0, 0, 0, 0.3 * a));
    canvas.scale(_faceDir, 1);
    _ink.reset(alpha: a * 0.9);
    BossPainters.nightmare(canvas, _ink, _frame, slash: 0, real: false);
    canvas.restore();
  }
}
