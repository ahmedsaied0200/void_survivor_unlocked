import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../core/config/game_config.dart';
import '../../../core/config/view_config.dart';
import '../../../models/boss_model.dart';
import '../../../models/enemy_model.dart';
import '../../../models/weapon_model.dart';
import '../../game_events.dart';
import '../../render/depth_layer.dart';
import '../../void_survivor_game.dart';

/// Common base for everything the player can shoot: zombies, hybrids,
/// bosses and boss decoys. Handles health, hit feedback, knockback,
/// targeting visibility and the death lifecycle.
abstract class Hostile extends PositionComponent with HasGameReference<VoidSurvivorGame>, DepthSprite {
  Hostile({
    required this.maxHealth,
    required this.radius,
    super.position,
    super.priority = 30,
  })  : health = maxHealth,
        super(size: Vector2.all(radius * 2), anchor: Anchor.center);

  double maxHealth;
  double health;
  double radius;

  /// 0..1, below [targetableVisibility] the hostile cannot be auto-aimed.
  double visibility = 1;
  static const double targetableVisibility = 0.5;

  /// Multiplier on all incoming damage (armor shields, vulnerability).
  double incomingDamageMultiplier = 1;

  /// Knockback resistance.
  double mass = 1;

  bool dead = false;
  double deathTimer = 0;
  double get deathDuration => 0.45;

  double hitFlash = 0;
  final Vector2 knockback = Vector2.zero();

  /// Whether killing it is required to finish the wave.
  bool countsForWave = true;

  /// Removed (without rewards) when its wave ends, like ambush extras.
  bool waveBound = false;

  /// Summoned by another enemy/boss (no wave requirement, reduced rewards).
  bool summoned = false;

  /// Boss decoys: die in one hit, give nothing.
  bool get isDecoy => false;
  bool get isBoss => false;
  bool get isHybrid => false;
  bool get isElite => false;
  EnemyKind? get kind => null;
  BossType? get bossType => null;

  int get coinReward;
  int get xpReward;

  // Steering state while walking around cover (see ObstacleField).
  Object? slideObstacle;
  double slideSign = 1;
  double slideLost = 0;

  /// Speed used to slide along an obstacle that is in the way.
  double get slideSpeed => 70;

  // Burning (flamethrower): damage over time, ticked twice a second.
  double burnTime = 0;
  double burnDps = 0;
  double _burnTick = 0;

  /// How often burn damage is applied.
  static const double burnTickSeconds = 0.5;
  WeaponId? _burnWeapon;

  bool get isBurning => burnTime > 0 && !dead;

  void ignite(double dps, double seconds, WeaponId weapon) {
    if (dead) return;
    burnDps = math.max(burnDps, dps);
    burnTime = math.max(burnTime, seconds);
    _burnWeapon = weapon;
  }

  /// Last damage source (for kill attribution).
  WeaponId? lastWeapon;
  DamageVia lastVia = DamageVia.other;

  bool get targetable => !dead && !intangible && visibility >= targetableVisibility && isMounted;

  /// Bullets pass through it (underground, knocked down).
  bool get intangible => false;

  /// Never moves (nests): exempt from straggler regrouping.
  bool get stationary => false;
  double get healthFraction => (health / maxHealth).clamp(0, 1);

  /// Applies damage. Returns damage actually dealt.
  double applyDamage(double amount, {required DamageVia via, WeaponId? weapon, double knock = 0, Vector2? from}) {
    if (dead || amount <= 0) return 0;
    final dealt = math.min(health, amount * incomingDamageMultiplier);
    health -= dealt;
    hitFlash = 1;
    lastVia = via;
    lastWeapon = weapon;
    onDamaged(dealt);
    if (knock > 0 && from != null) {
      final dx = position.x - from.x, dy = position.y - from.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > 0.001) {
        knockback.x += dx / d * knock / mass;
        knockback.y += dy / d * knock / mass;
      }
    }
    game.onHostileDamaged(this, dealt);
    if (health <= 0) kill();
    return dealt;
  }

  /// Kills without rewards when [silent] (e.g. clearing summons).
  void kill({bool silent = false}) {
    if (dead) return;
    dead = true;
    health = 0;
    deathTimer = 0;
    onDeath(silent: silent);
    game.onHostileKilled(this, silent: silent);
  }

  void onDamaged(double amount) {}
  void onDeath({required bool silent}) {}

  /// Per-frame behaviour while alive.
  void tick(double dt);

  @override
  void update(double dt) {
    if (dead) {
      deathTimer += dt;
      if (deathTimer >= deathDuration) removeFromParent();
      return;
    }
    hitFlash = math.max(0, hitFlash - dt * 8);
    if (burnTime > 0) {
      burnTime -= dt;
      _burnTick += dt;
      if (_burnTick >= burnTickSeconds) {
        _burnTick -= burnTickSeconds;
        game.effects.sparkle(position.x, position.y, const Color(0xFFE8862E), amount: 3, force: 60);
        applyDamage(burnDps * burnTickSeconds, via: DamageVia.weapon, weapon: _burnWeapon);
        if (dead) return;
      }
      if (burnTime <= 0) burnDps = 0;
    }
    if (!knockback.isZero()) {
      position.x += knockback.x * dt;
      position.y += knockback.y * dt;
      knockback.scale(math.max(0, 1 - dt * 10));
      if (knockback.length2 < 1) knockback.setZero();
    }
    tick(dt);
    position.x = position.x.clamp(radius + WorldConfig.wallInset, WorldConfig.width - radius - WorldConfig.wallInset);
    position.y = position.y.clamp(radius + WorldConfig.wallInset, WorldConfig.height - radius - WorldConfig.wallInset);
    final obs = game.obstacles;
    if (obs != null) {
      if (isBoss) {
        obs.crushBy(this);
      } else {
        obs.resolveHostile(this, dt);
      }
    }
  }

  // ------------------------------------------------------------ drawing

  @override
  double get depthX => position.x;
  @override
  double get depthY => position.y;
  @override
  double get spriteHeight => radius * ViewConfig.humanoidHeight;

  /// Point above the head, for floating numbers.
  double get headY => position.y - spriteHeight - 4;

  /// Height on the body where hits land visually.
  double get hitY => position.y - math.min(ViewConfig.bodyLift, spriteHeight * 0.6);

  /// Hostiles are drawn by the depth layer through [paintSprite].
  @override
  void render(Canvas canvas) {}

  /// Distance to the player's center.
  double distanceToPlayer() => position.distanceTo(game.player.position);

  double angleToPlayer() =>
      math.atan2(game.player.position.y - position.y, game.player.position.x - position.x);
}
