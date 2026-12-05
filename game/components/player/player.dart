import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../core/config/game_config.dart';
import '../../../models/melee_model.dart';
import '../../../models/weapon_model.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/math_utils.dart';
import '../../render/depth_layer.dart';
import '../../void_survivor_game.dart';
import 'survivor_painter.dart';

/// Runtime stats of the player for the current run. Built from permanent
/// progression (loadout) when the run starts.
class PlayerStats {
  PlayerStats({
    required this.maxHealth,
    required this.speed,
    required this.damageResistance,
  });

  double maxHealth;
  final double speed;
  final double damageResistance;
}

/// The survivor. Owns movement, facing, health/shield and death; combat is
/// handled by the weapon system which reads [aimAngle] and [position].
class Player extends PositionComponent with HasGameReference<VoidSurvivorGame>, DepthSprite {
  Player({required this.stats, SurvivorGear? gear})
      : health = stats.maxHealth,
        gear = gear ?? SurvivorGear.standard,
        super(
          size: Vector2.all(PlayerConfig.radius * 2),
          anchor: Anchor.center,
          priority: 40,
        );

  final PlayerStats stats;
  /// Outfit, headgear, back item and weapon finish.
  final SurvivorGear gear;
  double health;

  /// Shield hit points currently absorbing damage (0 = no shield).
  double shield = 0;
  double shieldMax = 0;

  final Vector2 velocity = Vector2.zero();
  final Vector2 _targetVelocity = Vector2.zero();

  /// Direction the body/gun faces (radians). Set by auto-aim when a target
  /// exists, otherwise follows movement.
  double aimAngle = 0;
  double _bodyAngle = 0;
  bool hasAimTarget = false;

  bool get isDead => _dead;
  bool _dead = false;
  double _deathTime = 0;

  double _invulnerable = 0;
  double _hurtFlash = 0;
  double _shieldFlash = 0;
  double _walkCycle = 0;
  double _recoil = 0;
  double _time = 0;

  /// Seconds since last damage taken (used by achievements/challenges).
  double timeSinceDamage = 0;

  double get radius => PlayerConfig.radius;
  double get healthFraction => (health / stats.maxHealth).clamp(0, 1);

  // Paints (allocated once).
  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _shieldPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  final Paint _shieldFill = Paint();

  /// Visual weapon dimensions; the weapon system updates them per weapon.
  double gunLength = 20;
  double gunWidth = 6;
  Color gunAccent = Palette.accent;
  GunStyle gunStyle = GunStyle.standard;
  /// Carried melee weapon (drawn holstered) and its current strike.
  MeleeId? meleeStyle;
  bool meleeActive = false;
  double _meleeSwing = 0;
  double _meleeAim = 0;
  double _meleeHold = 0;

  /// Starts the melee swing animation.
  /// Called by the melee system for every strike.
  void onMelee(double aim, {required bool continuous}) {
    _meleeAim = aim;
    meleeActive = true;
    if (continuous) {
      _meleeHold = 0.25;
    } else {
      _meleeSwing = 1;
    }
  }

  /// Where bullets start, on the ground plane (they are drawn lifted by
  /// [ViewConfig.bodyLift]).
  Vector2 get muzzle {
    final l = gunLength * 1.25 + radius * 0.3;
    return Vector2(position.x + math.cos(aimAngle) * l, position.y + math.sin(aimAngle) * l);
  }

  void onShot() => _recoil = 1;

  /// Applies damage after resistance and shield. Returns health lost.
  double takeDamage(double amount, {bool ignoreInvulnerability = false}) {
    if (_dead || amount <= 0) return 0;
    if (_invulnerable > 0 && !ignoreInvulnerability) return 0;

    var dmg = amount * (1 - (stats.damageResistance + game.mods.resistance).clamp(0, 0.8));
    timeSinceDamage = 0;

    if (shield > 0) {
      final absorbed = math.min(shield, dmg);
      shield -= absorbed;
      dmg -= absorbed;
      _shieldFlash = 1;
      game.onShieldAbsorbed(absorbed, broken: shield <= 0);
      if (shield <= 0) shield = 0;
    }

    if (dmg > 0) {
      health -= dmg;
      _hurtFlash = 1;
      _invulnerable = ignoreInvulnerability ? _invulnerable : PlayerConfig.hitInvulnerability;
      game.onPlayerDamaged(dmg);
      if (health <= 0) {
        health = 0;
        _die();
      }
    }
    return dmg;
  }

  void heal(double amount) {
    if (_dead) return;
    health = math.min(stats.maxHealth, health + amount);
  }

  /// Raises max health for the rest of the run; with [heal] the new health
  /// is filled in as well.
  void addMaxHealth(double amount, {bool heal = true}) {
    stats.maxHealth += amount;
    if (heal) this.heal(amount);
  }

  void grantShield(double amount) {
    shieldMax = amount;
    shield = amount;
  }

  void _die() {
    _dead = true;
    _deathTime = 0;
    shield = 0;
    velocity.setZero();
    game.onPlayerDied();
  }

  @override
  void update(double dt) {
    _time += dt;
    if (_dead) {
      _deathTime += dt;
      return;
    }
    timeSinceDamage += dt;
    _invulnerable = math.max(0, _invulnerable - dt);
    _hurtFlash = math.max(0, _hurtFlash - dt * 5);
    _shieldFlash = math.max(0, _shieldFlash - dt * 4);
    _recoil = math.max(0, _recoil - dt * 12);
    _meleeSwing = math.max(0, _meleeSwing - dt * 4.5);
    _meleeHold = math.max(0, _meleeHold - dt);

    // Smooth acceleration toward joystick target (normalized input).
    final move = game.input.move;
    _targetVelocity
      ..setFrom(move)
      ..scale(stats.speed * game.playerSpeedMultiplier * game.mods.moveSpeedMul);
    final t = 1 - math.exp(-PlayerConfig.acceleration * dt);
    velocity.x += (_targetVelocity.x - velocity.x) * t;
    velocity.y += (_targetVelocity.y - velocity.y) * t;
    if (move.isZero() && velocity.length2 < 4) velocity.setZero();

    position.x += velocity.x * dt;
    position.y += velocity.y * dt;

    // Keep inside the perimeter.
    position.x = position.x.clamp(radius + WorldConfig.wallInset, WorldConfig.width - radius - WorldConfig.wallInset);
    position.y = position.y.clamp(radius + WorldConfig.wallInset, WorldConfig.height - radius - WorldConfig.wallInset);

    game.obstacles?.pushOut(position, radius * 0.8);
    final speed = velocity.length;
    _walkCycle += dt * (speed / 22);

    // Facing: aim target wins, otherwise movement direction.
    if (!hasAimTarget && speed > 20) {
      aimAngle = math.atan2(velocity.y, velocity.x);
    }
    _bodyAngle = rotateTowards(_bodyAngle, aimAngle, PlayerConfig.turnSpeed * dt);
  }


  // ------------------------------------------------------------ drawing

  /// Which side the body faces on screen (+1 right, -1 left). Changes only
  /// past a small dead zone so aiming straight up or down does not flicker.
  double faceDir = 1;
  final SurvivorFrame _frame = SurvivorFrame();

  /// Aim on screen mirrored into the facing side.
  double get _localAim => math.atan2(math.sin(_bodyAngle), math.cos(_bodyAngle).abs());

  @override
  double get depthX => position.x;
  @override
  double get depthY => position.y;
  @override
  double get spriteHeight => SurvivorPainter.height + 12;

  /// Point above the head for floating text.
  double get headY => position.y - SurvivorPainter.height - 6;

  void _updateFacing() {
    final c = math.cos(_bodyAngle);
    if (c > 0.2) {
      faceDir = 1;
    } else if (c < -0.2) {
      faceDir = -1;
    }
  }

  @override
  void render(Canvas canvas) {
    // Drawn by the depth layer (see [paintSprite]).
  }

  @override
  void paintSprite(Canvas canvas) {
    _updateFacing();
    final r = radius;
    canvas.save();
    canvas.translate(position.x, position.y);

    if (!_dead) {
      // Faint ground ring so the player is always easy to find in a crowd.
      _line
        ..color = Palette.accent.withValues(alpha: 0.35)
        ..strokeWidth = 1.5;
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 2.8, height: r * 1.3), _line);
    } else {
      final t = (_deathTime / TimingConfig.deathSequence).clamp(0.0, 1.0);
      _p.color = Palette.bloodDark.withValues(alpha: 0.85 * math.min(1, t * 3));
      canvas.drawOval(Rect.fromCenter(center: Offset(-faceDir * r * 1.2 * t, 2), width: r * (1.6 + t * 3.2), height: r * (0.8 + t * 1.2)), _p);
    }

    canvas.save();
    canvas.scale(faceDir, 1);
    final f = _frame
      ..walk = _walkCycle
      ..stride = _dead ? 0 : (velocity.length / stats.speed).clamp(0.0, 1.0)
      ..aim = _localAim
      ..kick = _recoil
      ..melee = meleeStyle
      ..meleeSwing = _meleeSwing
      ..meleeHold = _meleeHold > 0
      ..meleeAim = math.atan2(math.sin(_meleeAim), math.cos(_meleeAim) * faceDir)
      ..hurt = _hurtFlash
      ..time = _time
      ..alpha = 1;
    if (_dead) {
      // Falls backwards and fades a little.
      final t = (_deathTime / TimingConfig.deathSequence).clamp(0.0, 1.0);
      final fall = Curves.easeIn(math.min(1, t * 1.6));
      canvas.rotate(-fall * math.pi / 2);
      f
        ..alpha = 1 - t * 0.35
        ..aim = 0.6;
    }
    SurvivorPainter.paint(
      canvas,
      f,
      gear: gear,
      style: gunStyle,
      gunLength: gunLength,
      gunWidth: gunWidth,
      gunAccent: gunAccent,
    );
    canvas.restore();

    if (!_dead && (shield > 0 || _shieldFlash > 0)) {
      final frac = shieldMax > 0 ? shield / shieldMax : 0.0;
      final body = Rect.fromCenter(center: Offset(0, -SurvivorPainter.height * 0.48), width: r * 3.2, height: SurvivorPainter.height * 1.25);
      _shieldFill.color = Palette.shield.withValues(alpha: 0.05 + 0.16 * _shieldFlash);
      _shieldPaint.color = Palette.shield.withValues(alpha: 0.25 + 0.35 * frac + 0.3 * _shieldFlash);
      canvas.drawOval(body, _shieldFill);
      // Segmented ring reads as equipment, not a neon glow.
      const segs = 12;
      for (var i = 0; i < segs; i++) {
        if (i / segs > frac && _shieldFlash <= 0) continue;
        final a0 = i * math.pi * 2 / segs + _time * 0.4;
        canvas.drawArc(body, a0, math.pi * 2 / segs * 0.7, false, _shieldPaint);
      }
    }
    canvas.restore();
  }
}
