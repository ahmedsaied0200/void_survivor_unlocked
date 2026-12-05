import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../core/config/economy_config.dart';
import '../../../core/utils/math_utils.dart';
import '../../../models/enemy_model.dart';
import '../../../core/config/elite_config.dart';
import '../../../core/config/zombie_config.dart';


import '../../../core/config/mode_config.dart';
import '../../../models/weapon_model.dart';
import '../../game_events.dart';
import 'burn_painter.dart';
import 'enemy_abilities.dart';
import 'enemy_brains.dart';
import 'enemy_painter.dart';
import 'hostile.dart';

/// A zombie or hybrid. Behaviour = one movement [brain] + a list of
/// composable [abilities] built from its [EnemyDef].
class Enemy extends Hostile {
  Enemy({
    required this.def,
    required double healthMultiplier,
    required double damageMultiplier,
    required double speedMultiplier,
    required this.wave,
    required Vector2 position,
    bool summoned = false,
    this.elite,
  })  : baseDamage = def.damage * damageMultiplier,
        speed = def.speed * speedMultiplier * (elite == EliteMod.swift ? EliteConfig.swiftSpeed : 1),
        seed = math.Random().nextDouble() * 100,
        super(
          maxHealth: def.health * healthMultiplier * (elite != null ? EliteConfig.healthMultiplier : 1),
          radius: def.radius * (elite != null ? EliteConfig.sizeMultiplier : 1),
          position: position,
        ) {
    mass = def.mass * (elite != null ? 1.5 : 1);
    if (elite == EliteMod.armored) incomingDamageMultiplier = EliteConfig.armoredDamageTaken;
    this.summoned = summoned;
    countsForWave = !summoned;
    brain = switch (def.brain) {
      BrainType.chase => ChaseBrain(),
      BrainType.kite => KiteBrain(def.preferredDistance),
      BrainType.flank => FlankBrain(strikeDistance: def.spit != null ? def.preferredDistance : 0),
    };
    if (def.melee != null) abilities.add(MeleeAbility(def.melee!));
    if (def.slam != null) abilities.add(SlamAbility(def.slam!));
    if (def.spit != null) abilities.add(SpitAbility(def.spit!));
    if (def.explode != null) abilities.add(ExplodeAbility(def.explode!));
    if (def.summon != null) abilities.add(SummonAbility(def.summon!));
    if (def.charge != null) abilities.add(ChargeAbility(def.charge!));
    if (def.toxicAura != null) abilities.add(ToxicAuraAbility(def.toxicAura!));
    if (def.scream != null) abilities.add(ScreamAbility(def.scream!));
    if (def.stealth != null) {
      stealth = StealthAbility(def.stealth!);
      abilities.add(stealth!);
    }
    abilities.sort((a, b) => b.priority.compareTo(a.priority));
    underground = def.burrows;

  }

  final EnemyDef def;
  final int wave;
  final double baseDamage;

  /// Current hit damage (screamer buffs, revived rage).
  double get damage => baseDamage * _buffDamage * (revived ? ZombieConfig.revivedDamage : 1);

  // ---- Screamer buff.
  double _buffTimer = 0;
  double _buffSpeed = 1;
  double _buffDamage = 1;
  bool get buffed => _buffTimer > 0;

  void buff(double speedMul, double damageMul, double seconds) {
    _buffSpeed = speedMul;
    _buffDamage = damageMul;
    _buffTimer = math.max(_buffTimer, seconds);
  }

  // ---- Burrower.
  bool underground = false;
  double _dirtTimer = 0;

  // ---- Reviver.
  bool revived = false;
  double _downTimer = 0;
  bool get isDowned => _downTimer > 0;

  /// 0..1 how far it has fallen (1 = flat on the ground).
  double get downPose => isDowned ? math.min(1, (ZombieConfig.reviveDelay - _downTimer) * 4) : 0;

  /// 0..1 while getting back up.
  double risePose = 0;

  @override
  bool get intangible => underground || isDowned;

  @override
  double applyDamage(double amount, {required DamageVia via, WeaponId? weapon, double knock = 0, Vector2? from}) {
    if (underground || isDowned) return 0;
    if (def.frontShield < 1 && from != null && (via == DamageVia.weapon || via == DamageVia.melee || via == DamageVia.companion || via == DamageVia.turret)) {
      // Riot shield: hits from the front barely get through.
      final toSource = math.atan2(from.y - position.y, from.x - position.x);
      if (wrapAngle(toSource - facing).abs() <= def.shieldArcDegrees * math.pi / 360) {
        amount *= def.frontShield;
        knock *= 0.2;
        if (_shieldSpark <= 0) {
          _shieldSpark = 0.08;
          game.effects.impact(position.x + math.cos(facing) * radius, hitY, toSource, const Color(0xFFD8DCDE));
        }
      }
    }
    return super.applyDamage(amount, via: via, weapon: weapon, knock: knock, from: from);
  }

  double _shieldSpark = 0;

  @override
  void kill({bool silent = false}) {
    if (def.revives && !revived && !silent && !dead) {
      // First death: drops to the ground and gets back up enraged.
      health = 0;
      _downTimer = ZombieConfig.reviveDelay;
      _vel.setZero();
      knockback.setZero();
      game.effects.blood(position.x, hitY, def.primary, amount: 6, force: 120);
      return;
    }
    super.kill(silent: silent);
  }

  void _rise() {
    revived = true;
    risePose = 1;
    health = maxHealth * ZombieConfig.reviveHealth;
    game.effects.text('RISES AGAIN', position.x, headY - 8, const Color(0xFFC0392B), size: 12, life: 0.9);
    game.effects.ring(position.x, position.y, radius * 2.5, const Color(0xFFC0392B), life: 0.4);
  }
  final double speed;
  final double seed;
  late final EnemyBrain brain;
  final List<EnemyAbility> abilities = [];
  StealthAbility? stealth;

  // Animation / state read by abilities and the painter.
  double animTime = 0;
  double walkCycle = 0;
  double facing = 0;
  double attackPose = 0;
  double slamPose = 0;
  double castGlow = 0;
  double fuseProgress = 0;
  double lungeTimer = 0;
  double stealthSpeed = 1;
  double spawnFade = 0;

  double _lock = 0;
  double _slowMul = 1;
  double _slowTimer = 0;
  final Vector2 _vel = Vector2.zero();
  final Vector2 _dir = Vector2.zero();

  @override
  bool get isHybrid => def.isHybrid;
  @override
  EnemyKind get kind => def.kind;

  @override
  int get coinReward => (def.coins * RewardConfig.coinMultiplier(wave) * (summoned ? 0.4 : 1) * _eliteReward).round();
  @override
  int get xpReward => (def.xp * RewardConfig.xpMultiplier(wave) * (summoned ? 0.4 : 1) * _eliteReward).round();

  /// Elite modifier (null = ordinary infected).
  final EliteMod? elite;
  double _sinceHit = 99;

  double get _eliteReward => elite != null ? EliteConfig.rewardMultiplier : 1;

  @override
  bool get isElite => elite != null;

  /// Chases the escorted survivor instead of the player (escort mode).
  bool huntsEscort = false;

  /// Writes the unit direction toward (tx, ty) into [out]. Cover is
  /// handled by sliding along it (see ObstacleField.resolveHostile).
  void steerTo(double tx, double ty, Vector2 out) {
    out.setValues(tx - position.x, ty - position.y);
    if (out.length2 > 0.0001) out.normalize();
  }

  /// Where chasing brains walk to.
  Vector2 get goal {
    final npc = game.escort?.npc;
    return huntsEscort && npc != null && !npc.dead ? npc.position : game.player.position;
  }

  @override
  double get slideSpeed => speed;

  static final Paint _eliteGlow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
  static final Paint _eliteRing = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final Paint _eliteMark = Paint();

  /// Cached drawing look (built by [EnemyPainter]) and screen facing.
  Object? look;
  double faceDir = 1;

  @override
  double get spriteHeight => EnemyPainter.heightOf(def) * (elite != null ? EliteConfig.sizeMultiplier : 1);

  @override
  void paintSprite(Canvas canvas) {
    canvas.save();
    canvas.translate(position.x, position.y);
    final mod = elite;
    if (mod != null && !dead) {
      // Pulsing ground ring and a soft glow in the modifier's colour.
      final pulse = 0.5 + 0.5 * math.sin(animTime * 5);
      final w = radius * 2.8;
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 1.25, height: w * 0.55),
          _eliteGlow..color = mod.color.withValues(alpha: 0.18 + 0.12 * pulse));
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.45),
          _eliteRing..color = mod.color.withValues(alpha: (0.55 + 0.35 * pulse) * visibility * spawnFade));
      canvas.save();
      canvas.scale(EliteConfig.sizeMultiplier);
      EnemyPainter.paint(canvas, this);
      canvas.restore();
      // Small marker above the head.
      final top = -spriteHeight - 14;
      canvas.drawPath(
          Path()
            ..moveTo(0, top)
            ..lineTo(5, top - 6)
            ..lineTo(0, top - 12)
            ..lineTo(-5, top - 6)
            ..close(),
          _eliteMark..color = mod.color.withValues(alpha: 0.9 * visibility));
    } else {
      EnemyPainter.paint(canvas, this);
    }
    if (isBurning) {
      // Flames licking the torso and legs.
      final h = spriteHeight;
      for (final y in [0.35, 0.65]) {
        canvas.save();
        canvas.translate(0, -h * y);
        paintBurnFlames(canvas, radius * 0.9, animTime, seed + y * 10);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  /// Moves underground straight at the player, leaving a trail of dirt,
  /// and bursts out once close.
  void _tunnel(double dt) {
    final p = game.player.position;
    final dx = p.x - position.x, dy = p.y - position.y;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d <= ZombieConfig.emergeRange || game.player.isDead) {
      underground = false;
      visibility = 1;
      lock(0.45);
      game.effects.blood(position.x, position.y - 6, const Color(0xFF5A4A34), amount: 14, force: 180);
      game.effects.ring(position.x, position.y, radius * 2.4, const Color(0xFF7A6A52), life: 0.35);
      game.cameraRig.shake(0.12);
      return;
    }
    final step = speed * ZombieConfig.tunnelSpeed * dt;
    position.x += dx / d * step;
    position.y += dy / d * step;
    walkCycle += dt * 8;
    _dirtTimer -= dt;
    if (_dirtTimer <= 0) {
      _dirtTimer = 0.12;
      game.effects.blood(position.x, position.y, const Color(0xFF5A4A34), amount: 1, force: 40);
    }
  }

  bool get isLocked => _lock > 0;
  double get currentSpeed => _vel.length;

  void lock(double seconds) => _lock = math.max(_lock, seconds);

  void slow(double multiplier, double seconds) {
    _slowMul = multiplier;
    _slowTimer = seconds;
  }

  bool anyBusy([EnemyAbility? except]) {
    for (final a in abilities) {
      if (!identical(a, except) && a.busy) return true;
    }
    return false;
  }

  @override
  void onDamaged(double amount) {
    _sinceHit = 0;
    // Taking damage while hidden briefly flickers the stalker into view.
    if (stealth?.hidden ?? false) visibility = math.max(visibility, 0.45);
  }

  @override
  void onDeath({required bool silent}) {
    for (final a in abilities) {
      a.onDeath(this);
    }
    game.hazards.cancelOwnedBy(this);
    if (!silent && elite == EliteMod.volatile) {
      game.combat.explode(
        x: position.x,
        y: position.y,
        radius: EliteConfig.volatileRadius,
        damage: 60,
        via: DamageVia.enemyExplosion,
        hurtsPlayer: true,
        playerDamage: EliteConfig.volatileDamage * game.waveDamageMultiplier,
        color: EliteMod.volatile.color,
      );
    }
    if (!silent && game.mods.volatileDead && elite != EliteMod.volatile) {
      game.combat.explode(
        x: position.x,
        y: position.y,
        radius: ModeConfig.volatileRadius,
        damage: 25,
        via: DamageVia.enemyExplosion,
        hurtsPlayer: true,
        playerDamage: ModeConfig.volatileDamage * game.waveDamageMultiplier,
        quiet: true,
        color: const Color(0xFFE08A2E),
      );
    }
    if (!silent) {
      game.effects.deathBurst(position.x, position.y, radius, def.primary, def.secondary, lift: spriteHeight * 0.5);
      _dismember();
    }
  }

  /// Limbs fly depending on what killed it: blasts tear bodies apart,
  /// heavy rounds and heavy blades take heads and arms.
  void _dismember() {
    final rnd = game.effects.random;
    final blast = lastVia == DamageVia.grenade || lastVia == DamageVia.enemyExplosion || lastVia == DamageVia.hazard;
    final heavy = lastWeapon == WeaponId.sniper || lastWeapon == WeaponId.crossbow || lastWeapon == WeaponId.shotgun;
    final blade = lastVia == DamageVia.melee;
    var count = 0;
    var head = false;
    if (blast) {
      count = 3 + rnd.nextInt(2);
      head = rnd.nextDouble() < 0.5;
    } else if (heavy) {
      count = rnd.nextDouble() < 0.5 ? 1 : 0;
      head = rnd.nextDouble() < 0.6;
    } else if (blade) {
      count = 1 + rnd.nextInt(2);
      head = rnd.nextDouble() < 0.25;
    } else if (rnd.nextDouble() < 0.25) {
      count = 1;
    }
    if (def.quadruped) head = false;
    if (count > 0 || head) game.effects.gibs(position.x, position.y, spriteHeight * 0.6, def.primary, count: count, head: head);
  }

  @override
  void tick(double dt) {
    animTime += dt;
    _sinceHit += dt;
    _shieldSpark = math.max(0, _shieldSpark - dt);
    risePose = math.max(0, risePose - dt * 2.5);
    if (_buffTimer > 0) {
      _buffTimer -= dt;
      if (_buffTimer <= 0) {
        _buffSpeed = 1;
        _buffDamage = 1;
      }
    }
    if (isDowned) {
      _downTimer -= dt;
      if (_downTimer <= 0) _rise();
      return;
    }
    if (underground) {
      _tunnel(dt);
      return;
    }
    if (elite == EliteMod.regenerating && _sinceHit > EliteConfig.regenDelay && health < maxHealth) {
      health = math.min(maxHealth, health + maxHealth * EliteConfig.regenPerSecond * dt);
    }
    spawnFade = math.min(1, spawnFade + dt * 3);
    _lock = math.max(0, _lock - dt);
    lungeTimer = math.max(0, lungeTimer - dt);
    if (_slowTimer > 0) {
      _slowTimer -= dt;
      if (_slowTimer <= 0) _slowMul = 1;
    }

    for (final a in abilities) {
      if (dead) return;
      a.update(this, dt);
    }
    if (dead) return;

    if (_lock <= 0) {
      brain.desired(this, dt, _dir);
      final s = speed * _slowMul * stealthSpeed * _buffSpeed * (revived ? ZombieConfig.revivedSpeed : 1);
      final t = smoothFactor(8, dt);
      _vel.x += (_dir.x * s - _vel.x) * t;
      _vel.y += (_dir.y * s - _vel.y) * t;
    } else {
      _vel.scale(math.max(0, 1 - dt * 10));
    }

    // Lunge forward a bit on melee hit (visual + reach feel).
    if (lungeTimer > 0) {
      position.x += math.cos(facing) * 120 * dt;
      position.y += math.sin(facing) * 120 * dt;
    }

    position.x += _vel.x * dt;
    position.y += _vel.y * dt;

    final sp = _vel.length;
    walkCycle += dt * sp / 14;

    // Facing: movement direction, or the player while standing/attacking.
    final wantFace = (sp > 15 && attackPose == 0) ? math.atan2(_vel.y, _vel.x) : angleToPlayer();
    if (def.charge == null || !isLocked) {
      facing = rotateTowards(facing, wantFace, 7 * dt);
    }

    _separate();
  }

  void _separate() {
    final grid = game.grid;
    final near = grid.query(position.x, position.y, radius * 2);
    for (var i = 0; i < near.length; i++) {
      final o = near[i];
      if (identical(o, this) || o.dead) continue;
      final dx = position.x - o.position.x, dy = position.y - o.position.y;
      final rr = radius + o.radius;
      final d2 = dx * dx + dy * dy;
      if (d2 >= rr * rr || d2 < 0.0001) continue;
      final d = math.sqrt(d2);
      final overlap = (rr - d);
      // Heavier enemies push lighter ones.
      final share = o.mass / (mass + o.mass);
      position.x += dx / d * overlap * share * 0.5;
      position.y += dy / d * overlap * share * 0.5;
    }
    // Do not overlap the player body.
    final p = game.player;
    if (!p.isDead) {
      final dx = position.x - p.position.x, dy = position.y - p.position.y;
      final rr = radius + p.radius * 0.8;
      final d2 = dx * dx + dy * dy;
      if (d2 < rr * rr && d2 > 0.0001) {
        final d = math.sqrt(d2);
        position.x += dx / d * (rr - d);
        position.y += dy / d * (rr - d);
      }
    }
  }

}
