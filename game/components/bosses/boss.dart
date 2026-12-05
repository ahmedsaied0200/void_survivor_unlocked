import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../core/config/difficulty_config.dart';
import '../../../core/config/enemy_config.dart';
import '../../../core/config/game_config.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/math_utils.dart';
import '../../render/ink.dart';
import 'boss_painters.dart';
import '../../../models/boss_model.dart';
import '../../../models/enemy_model.dart';
import '../../../models/weapon_model.dart';
import '../../game_events.dart';
import '../../systems/hazard_system.dart';
import '../enemies/enemy.dart';
import '../enemies/hostile.dart';

/// One boss attack. [run] is a generator script: each `yield` value is the
/// number of seconds to wait before continuing (`yield 0` = next frame).
class BossMove {
  BossMove(this.name, this.run, {this.minPhase = 1, this.weight = 1, this.weightByPhase});

  final String name;
  final Iterable<double> Function() run;
  final int minPhase;
  final double weight;

  /// Optional per-phase weight override (index 0 = phase 1).
  final List<double>? weightByPhase;

  double weightFor(int phase) {
    final w = weightByPhase;
    if (w == null) return weight;
    return w[math.min(phase - 1, w.length - 1)];
  }
}

/// Base class for all six bosses: scaling, phases, entrance, the attack
/// scheduler, contact damage and shared attack helpers.
abstract class Boss extends Hostile {
  Boss({required this.def, required this.cycle, required Vector2 position, math.Random? random})
      : rnd = random ?? math.Random(),
        damageScale = DifficultyConfig.bossDamage(cycle),
        speedScale = DifficultyConfig.bossSpeed(cycle),
        cooldownScale = DifficultyConfig.bossCooldown(cycle),
        super(
          maxHealth: def.health * DifficultyConfig.bossHealth(cycle),
          radius: def.radius,
          position: position,
          priority: 35,
        ) {
    mass = 50;
    moves = buildMoves();
  }

  final BossDef def;
  final int cycle;
  final double damageScale;
  final double speedScale;
  final double cooldownScale;
  late final List<BossMove> moves;

  int phase = 1;
  double time = 0;
  double facing = 0;
  double entrance = 0;
  static const double entranceDuration = 1.6;
  double dt = 0;

  Iterator<double>? _action;
  BossMove? _currentMove;
  BossMove? _lastMove;
  double _wait = 0;
  double _idle = 2.0;
  double _contactCooldown = 0;
  double _phaseFlash = 0;
  final math.Random rnd;

  /// When true the boss stands still (attack windups/recoveries).
  bool rooted = false;

  /// Temporary vulnerability (weakness windows).
  double _vulnerable = 0;
  double _vulnerableMul = 1;

  /// Extra multiplier from abilities like armor shields.
  double armorMultiplier = 1;

  double get contactDamage => def.contactDamage * damageScale;
  double get moveSpeed => def.speed * speedScale;
  bool get inEntrance => entrance < entranceDuration;
  bool get isVulnerable => _vulnerable > 0;
  String? get currentMoveName => _currentMove?.name;

  @override
  bool get isBoss => true;
  @override
  BossType get bossType => def.type;
  @override
  int get coinReward => (def.coins * DifficultyConfig.bossRewardMultiplier(cycle)).round();
  @override
  int get xpReward => (def.xp * DifficultyConfig.bossRewardMultiplier(cycle)).round();

  @override
  bool get targetable => super.targetable && !inEntrance;

  // ------------------------------------------------------------ subclass

  List<BossMove> buildMoves();

  /// Movement between attacks.
  void idleMovement(double dt);

  /// Seconds to wait between attacks for the current phase.
  double idleTimeForPhase(int phase);

  /// Draws the boss standing, facing +x, feet at the origin. [h] is
  /// [bodyHeight]; [frame] and [ink] are prepared by [paintSprite].
  void renderBody(Canvas canvas, double h);

  /// Extra world-space effects drawn after the body (feet-relative canvas).
  void paintExtras(Canvas canvas) {}

  /// Standing height on screen.
  double get bodyHeight => radius * 2.8;

  @override
  double get spriteHeight => bodyHeight + 20;

  final Ink ink = Ink();
  final BossFrame frame = BossFrame();
  double _faceDir = 1;
  double _walk = 0;
  double _stride = 0;
  final Vector2 _lastPos = Vector2.zero();

  void onPhaseChanged(int newPhase) {}

  // -------------------------------------------------------------- helpers

  /// Moves are unlocked one phase earlier from the second cycle on, so
  /// repeated bosses introduce attack combinations sooner.
  int get effectivePhase => math.min(def.phaseCount, phase + (cycle >= 1 ? 1 : 0));

  double scaledWindup(double base) => base * math.max(0.75, cooldownScale);

  void makeVulnerable(double seconds, double multiplier) {
    _vulnerable = seconds;
    _vulnerableMul = multiplier;
  }

  void moveToward(double x, double y, double speed) {
    final dx = x - position.x, dy = y - position.y;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d < 1) return;
    position.x += dx / d * speed * dt;
    position.y += dy / d * speed * dt;
    facing = rotateTowards(facing, math.atan2(dy, dx), 4 * dt);
  }

  void faceTowards(double angle, double turnRate) {
    facing = rotateTowards(facing, angle, turnRate * dt);
  }

  void chasePlayer(double speedMul) {
    final p = game.player.position;
    moveToward(p.x, p.y, moveSpeed * speedMul);
  }

  /// Keep [distance] from the player while circling.
  void kitePlayer(double distance, double speedMul, {double strafe = 1}) {
    final p = game.player.position;
    final d = distanceToPlayer();
    final a = angleToPlayer();
    double vx, vy;
    if (d > distance + 60) {
      vx = math.cos(a);
      vy = math.sin(a);
    } else if (d < distance - 60) {
      vx = -math.cos(a);
      vy = -math.sin(a);
    } else {
      vx = -math.sin(a) * strafe;
      vy = math.cos(a) * strafe;
    }
    position.x += vx * moveSpeed * speedMul * dt;
    position.y += vy * moveSpeed * speedMul * dt;
    facing = rotateTowards(facing, math.atan2(p.y - position.y, p.x - position.x), 4 * dt);
  }

  Telegraph telegraphCircle(double x, double y, double radius, double duration, {Color? color, void Function(Telegraph)? onComplete}) =>
      game.hazards.addTelegraph(Telegraph(
        shape: TelegraphShape.circle,
        x: x,
        y: y,
        radius: radius,
        duration: duration,
        color: color ?? Palette.red,
        owner: this,
        onComplete: onComplete,
      ));

  Telegraph telegraphLine(double x, double y, double angle, double length, double width, double duration, {Color? color}) =>
      game.hazards.addTelegraph(Telegraph(
        shape: TelegraphShape.line,
        x: x,
        y: y,
        angle: angle,
        length: length,
        width: width,
        duration: duration,
        color: color ?? Palette.red,
        owner: this,
      ));

  /// Damages the player if inside the circle.
  bool hitCircle(double x, double y, double radius, double damage) {
    final p = game.player;
    if (p.isDead) return false;
    final rr = radius + p.radius * 0.5;
    if (dist2(p.position.x, p.position.y, x, y) < rr * rr) {
      p.takeDamage(damage);
      return true;
    }
    return false;
  }

  /// Summons [count] enemies around the boss from [kinds], respecting a
  /// per-boss active cap. Returns the spawned enemies.
  List<Enemy> summon(List<EnemyKind> kinds, int count, int maxActive) {
    final alive = game.hostiles.where((h) => h.summoned && !h.dead).length;
    final n = math.min(count + DifficultyConfig.bossExtraSupport(cycle), maxActive - alive);
    final out = <Enemy>[];
    for (var i = 0; i < n; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = radius + 50 + rnd.nextDouble() * 60;
      final kind = kinds[rnd.nextInt(kinds.length)];
      final e = game.spawner.spawnSummon(kind, position.x + math.cos(a) * d, position.y + math.sin(a) * d);
      if (e != null) out.add(e);
    }
    return out;
  }

  /// Basic kinds unlocked by the current wave (for wave-appropriate summons).
  List<EnemyKind> waveKinds({bool hybrids = false}) {
    final w = game.waves.wave;
    final list = EnemyConfig.defs.values
        .where((d) => d.unlockWave <= w && d.isHybrid == hybrids && d.summon == null)
        .map((d) => d.kind)
        .toList();
    return list.isEmpty ? [EnemyKind.walker] : list;
  }

  // ---------------------------------------------------------------- loop

  @override
  double applyDamage(double amount,
      {required DamageVia via, WeaponId? weapon, double knock = 0, Vector2? from}) {
    if (inEntrance) return 0;
    incomingDamageMultiplier = armorMultiplier * (_vulnerable > 0 ? _vulnerableMul : 1);
    // Bosses ignore knockback.
    return super.applyDamage(amount, via: via, weapon: weapon);
  }

  @override
  void onDamaged(double amount) {
    final frac = healthFraction;
    var newPhase = 1;
    for (final t in def.phaseThresholds) {
      if (frac <= t) newPhase++;
    }
    if (newPhase > phase) {
      phase = newPhase;
      _phaseFlash = 1;
      game.hud.flashMessage('PHASE $phase', color: def.accent);
      game.effects.ring(position.x, position.y, radius * 4, def.accent, life: 0.6);
      game.cameraRig.shake(0.35);
      game.audio.bossAttack();
      onPhaseChanged(phase);
    }
  }

  @override
  void onDeath({required bool silent}) {
    _action = null;
    game.hazards.cancelOwnedBy(this);
    game.effects.explosion(position.x, position.y, radius * 2.2, color: def.accent);
    game.effects.deathBurst(position.x, position.y, radius * 2, def.color, def.accent, lift: bodyHeight * 0.45);
    game.cameraRig.shake(0.8);
    game.audio.bossDeath();
  }

  @override
  double get deathDuration => 1.4;

  @override
  void update(double dt) {
    super.update(dt);
    // Walk animation follows how far the boss actually moved.
    if (dt > 0) {
      final moved = position.distanceTo(_lastPos);
      _lastPos.setFrom(position);
      if (moved < radius) {
        _walk += moved / (radius * 0.45);
        final target = (moved / dt / math.max(1, moveSpeed)).clamp(0.0, 1.2);
        _stride += (target - _stride) * math.min(1, dt * 8);
      }
    }
    if (dead) {
      // Lingering death explosions.
      if (rnd.nextDouble() < dt * 10) {
        final a = rnd.nextDouble() * math.pi * 2;
        final d = rnd.nextDouble() * radius;
        game.effects.explosion(position.x + math.cos(a) * d, position.y + math.sin(a) * d, radius * 0.5, color: def.accent);
      }
    }
  }

  @override
  void tick(double dt) {
    this.dt = dt;
    time += dt;
    _phaseFlash = math.max(0, _phaseFlash - dt * 2);
    _contactCooldown = math.max(0, _contactCooldown - dt);
    if (_vulnerable > 0) _vulnerable -= dt;

    if (inEntrance) {
      entrance += dt;
      facing = angleToPlayer();
      return;
    }

    if (_action != null) {
      _wait -= dt;
      if (_wait <= 0) {
        final it = _action!;
        if (it.moveNext()) {
          _wait = it.current;
        } else {
          _endAction();
        }
      }
    } else {
      rooted = false;
      idleMovement(dt);
      _idle -= dt;
      if (_idle <= 0) _startNextMove();
    }

    _contactDamage();
    position.x = position.x.clamp(radius + WorldConfig.wallInset, WorldConfig.width - radius - WorldConfig.wallInset);
    position.y = position.y.clamp(radius + WorldConfig.wallInset, WorldConfig.height - radius - WorldConfig.wallInset);
  }

  void _endAction() {
    _action = null;
    _currentMove = null;
    rooted = false;
    // From the third cycle, attacks may chain directly into another.
    if (cycle >= 2 && rnd.nextDouble() < 0.35) {
      _idle = 0.25;
    } else {
      _idle = idleTimeForPhase(phase) * cooldownScale;
    }
  }

  void _startNextMove() {
    final ep = effectivePhase;
    final available = moves.where((m) => m.minPhase <= ep).toList();
    if (available.isEmpty) {
      _idle = 1;
      return;
    }
    var total = 0.0;
    for (final m in available) {
      total += identical(m, _lastMove) && available.length > 1 ? m.weightFor(phase) * 0.25 : m.weightFor(phase);
    }
    var roll = rnd.nextDouble() * total;
    var pick = available.last;
    for (final m in available) {
      roll -= identical(m, _lastMove) && available.length > 1 ? m.weightFor(phase) * 0.25 : m.weightFor(phase);
      if (roll <= 0) {
        pick = m;
        break;
      }
    }
    _lastMove = pick;
    _currentMove = pick;
    _action = pick.run().iterator;
    _wait = 0;
  }

  void _contactDamage() {
    if (_contactCooldown > 0) return;
    final p = game.player;
    if (p.isDead) return;
    final rr = radius * 0.9 + p.radius;
    if (position.distanceToSquared(p.position) < rr * rr) {
      p.takeDamage(contactDamage);
      _contactCooldown = 0.8;
      // Push the player out so they don't get stuck inside.
      final a = angleToPlayer();
      p.position.x += math.cos(a) * 30;
      p.position.y += math.sin(a) * 30;
    }
  }

  // -------------------------------------------------------------- render

  final Paint _auraPaint = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  @override
  void paintSprite(Canvas canvas) {
    final r = radius;
    final h = bodyHeight;
    final c = math.cos(facing);
    if (c > 0.2) {
      _faceDir = 1;
    } else if (c < -0.2) {
      _faceDir = -1;
    }
    canvas.save();
    canvas.translate(position.x, position.y);

    var scale = 1.0;
    var alpha = visibility;
    var rise = 0.0;
    if (inEntrance) {
      final t = entrance / entranceDuration;
      scale = 0.3 + 0.7 * Curves.easeOutBack(t);
      alpha *= math.min(1, t * 2);
      rise = (1 - t) * h * 0.25;
      _ringPaint.color = def.accent.withValues(alpha: 1 - t);
      final rr = r * (1 + (1 - t) * 3);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rr * 2, height: rr * 0.9), _ringPaint);
    }
    var fall = 0.0;
    if (dead) {
      final t = (deathTimer / deathDuration).clamp(0.0, 1.0);
      fall = Curves.easeIn(math.min(1, t * 1.3));
      alpha *= 1 - t;
    }
    if (alpha <= 0.01) {
      canvas.restore();
      return;
    }

    // Aura and contact shadow on the ground.
    _auraPaint.color = def.accent.withValues(alpha: (0.08 + 0.04 * math.sin(time * 3) + _phaseFlash * 0.3) * alpha);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 3.2 * scale, height: r * 1.5 * scale), _auraPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(r * 0.08, 0), width: r * 2.3 * scale, height: r * 0.85 * scale),
        Paint()..color = Color.fromRGBO(0, 0, 0, 0.42 * alpha));
    if (isVulnerable && !dead) {
      _ringPaint.color = Palette.amber.withValues(alpha: 0.5 + 0.4 * math.sin(time * 14));
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 2.8, height: r * 1.2), _ringPaint);
    }

    canvas.save();
    canvas.translate(0, rise);
    canvas.scale(_faceDir * scale, scale);
    if (fall > 0) canvas.rotate(-fall * math.pi / 2);
    frame
      ..height = h
      ..time = time
      ..walk = _walk
      ..stride = _stride.clamp(0.0, 1.0)
      ..accent = def.accent;
    ink.reset(flash: dead ? 0 : hitFlash);
    if (alpha < 1) {
      canvas.saveLayer(Rect.fromLTRB(-h * 1.5, -h * 1.6, h * 1.5, h * 0.3), Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
      renderBody(canvas, h);
      canvas.restore();
    } else {
      renderBody(canvas, h);
    }
    canvas.restore();
    paintExtras(canvas);
    canvas.restore();
  }
}

