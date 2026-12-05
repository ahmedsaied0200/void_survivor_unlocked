import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/config/game_config.dart';
import '../../core/theme/palette.dart';
import '../../models/statistics_model.dart';
import '../components/enemies/enemy.dart';
import '../render/depth_layer.dart';
import '../render/humanoid.dart';
import '../render/ink.dart';
import '../void_survivor_game.dart';

/// Escort mode tuning.
class EscortConfig {
  const EscortConfig._();

  static const double npcHealth = 420;
  static const double npcSpeed = 58;
  static const double npcRadius = 15;

  /// The survivor only walks while the player is this close.
  static const double followRange = 230;

  /// Checkpoints per route; after the last one a new route is drawn.
  static const int checkpointsPerRoute = 4;
  static const double checkpointRadius = 70;
  static const double minLeg = 900;
  static const double healOnCheckpoint = 0.3;

  /// Share of spawned infected that go for the survivor instead of you.
  static const double hunterShare = 0.4;

  static int checkpointCoins(int wave) => 60 + 10 * wave;
}

/// Runs escort mode: the survivor, its random route and the checkpoints.
/// Draws the route markers on the ground; the survivor itself is drawn in
/// depth order with everyone else.
class EscortSystem extends Component with HasGameReference<VoidSurvivorGame> {
  EscortSystem({math.Random? random})
      : _rnd = random ?? math.Random(),
        super(priority: 21);

  final math.Random _rnd;
  late final EscortNpc npc;
  final List<Vector2> route = [];
  int _leg = 0;
  int checkpointsReached = 0;
  double _time = 0;
  bool lost = false;

  double get hunterShare => EscortConfig.hunterShare;
  Vector2 get nextCheckpoint => route[_leg];
  int get legInRoute => _leg;

  @override
  Future<void> onLoad() async {
    npc = EscortNpc(this)..position = game.player.position + Vector2(36, 18);
    await game.world.add(npc);
    _newRoute(npc.position);
  }

  /// Random checkpoints spread across the map, far enough apart to make
  /// each leg a trek, and never inside cover. Different every run.
  void _newRoute(Vector2 from) {
    route.clear();
    _leg = 0;
    const m = WorldConfig.wallInset + 160;
    var prev = from.clone();
    for (var i = 0; i < EscortConfig.checkpointsPerRoute; i++) {
      Vector2? best;
      var bestScore = -1.0;
      for (var attempt = 0; attempt < 40; attempt++) {
        final c = Vector2(m + _rnd.nextDouble() * (WorldConfig.width - m * 2), m + _rnd.nextDouble() * (WorldConfig.height - m * 2));
        if (game.obstacles?.overlaps(c.x, c.y, EscortConfig.checkpointRadius * 0.6) ?? false) continue;
        final d = c.distanceTo(prev);
        if (d >= EscortConfig.minLeg) {
          best = c;
          break;
        }
        if (d > bestScore) {
          bestScore = d;
          best = c;
        }
      }
      final c = best ?? Vector2(WorldConfig.width / 2, WorldConfig.height / 2);
      route.add(c);
      prev = c;
    }
  }

  void onCheckpoint() {
    checkpointsReached++;
    final wave = math.max(1, game.waves.wave);
    final coins = EscortConfig.checkpointCoins(wave);
    game.grantRewards(coins, 20 + wave * 3, at: npc.position.clone()..y -= 60);
    npc.heal(EscortConfig.npcHealth * EscortConfig.healOnCheckpoint);
    game.runStats.delta.addCounter(StatKeys.escortCheckpoints);
    game.runStats.delta.recordMax(StatKeys.bestEscortCheckpoints, checkpointsReached.toDouble());
    game.hud.toast('CHECKPOINT $checkpointsReached REACHED', '+$coins coins  •  survivor patched up', Palette.toxin);
    game.effects.ring(npc.position.x, npc.position.y, 120, Palette.toxin, life: 0.7);
    game.audio.waveComplete();
    game.haptics.medium();
    _leg++;
    if (_leg >= route.length) _newRoute(npc.position);
  }

  void onNpcDown() {
    if (lost) return;
    lost = true;
    game.onEscortLost();
  }

  @override
  void update(double dt) {
    _time += dt;
  }

  // ---------------------------------------------------- ground markers

  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    if (route.isEmpty) return;
    // Dotted path from the survivor to the next checkpoint and beyond.
    Vector2 from = npc.position;
    for (var i = _leg; i < route.length; i++) {
      final to = route[i];
      final d = from.distanceTo(to);
      final n = (d / 26).floor();
      final dir = (to - from)..normalize();
      final shift = (_time * 30) % 26;
      _p.color = Palette.toxin.withValues(alpha: i == _leg ? 0.55 : 0.2);
      for (var k = 1; k < n; k++) {
        final pt = from + dir * (k * 26.0 + shift);
        canvas.drawCircle(Offset(pt.x, pt.y), i == _leg ? 2.6 : 1.8, _p);
      }
      from = to;
    }
    for (var i = _leg; i < route.length; i++) {
      final c = route[i];
      final current = i == _leg;
      final pulse = 0.5 + 0.5 * math.sin(_time * 3);
      final r = EscortConfig.checkpointRadius;
      _line
        ..strokeWidth = current ? 3 : 1.5
        ..color = Palette.toxin.withValues(alpha: current ? 0.5 + 0.3 * pulse : 0.25);
      canvas.drawOval(Rect.fromCenter(center: Offset(c.x, c.y), width: r * 2, height: r), _line);
      if (current) {
        // Flare: a tall column of light so the goal is visible from afar.
        _p.shader = Gradient.linear(Offset(c.x, c.y), Offset(c.x, c.y - 180),
            [Palette.toxin.withValues(alpha: 0.35 + 0.15 * pulse), Palette.toxin.withValues(alpha: 0)]);
        canvas.drawRect(Rect.fromLTWH(c.x - 10, c.y - 180, 20, 180), _p);
        _p.shader = null;
        _p.color = const Color(0xFFE8E2D4);
        canvas.drawRect(Rect.fromLTWH(c.x - 1.5, c.y - 46, 3, 46), _p);
        _p.color = Palette.toxin;
        canvas.drawPath(
            Path()
              ..moveTo(c.x + 1.5, c.y - 46)
              ..lineTo(c.x + 24, c.y - 39)
              ..lineTo(c.x + 1.5, c.y - 32)
              ..close(),
            _p);
      }
    }
  }
}

/// The survivor being escorted. Walks the route only while the player is
/// near, and draws infected that came for it.
class EscortNpc extends PositionComponent with HasGameReference<VoidSurvivorGame>, DepthSprite {
  EscortNpc(this.system) : super(priority: 38);

  final EscortSystem system;
  double health = EscortConfig.npcHealth;
  bool dead = false;
  bool waiting = false;
  double _walk = 0;
  double _speedNow = 0;
  double _hurt = 0;
  double _time = 0;
  double _faceDir = 1;
  double _stuckTimer = 0;
  double _sidestep = 0;
  double _sideSign = 1;
  final Vector2 _last = Vector2.zero();

  static const double bodyHeight = 15 * 3.2;
  final Ink _ink = Ink()..flashColor = const Color(0xFFB03028);
  final HumanPose _pose = HumanPose();
  static const HumanLook _look = HumanLook(
    height: bodyHeight,
    skin: Color(0xFFC49A78),
    shirt: Color(0xFF3E5A7A),
    pants: Color(0xFF2F3440),
    shoes: Color(0xFF3A2A1E),
    hair: Color(0xFF4A3424),
    eye: Color(0xFF221A14),
    bulk: 0.95,
  );

  double get healthFraction => (health / EscortConfig.npcHealth).clamp(0, 1);

  @override
  double get depthX => position.x;
  @override
  double get depthY => position.y;
  @override
  double get spriteHeight => bodyHeight + 30;

  void heal(double amount) => health = math.min(EscortConfig.npcHealth, health + amount);

  @override
  void update(double dt) {
    _time += dt;
    _hurt = math.max(0, _hurt - dt * 4);
    if (dead || game.isRunOver) {
      _speedNow = 0;
      return;
    }
    final target = system.nextCheckpoint;
    final toTarget = target - position;
    final dist = toTarget.length;
    if (dist <= EscortConfig.checkpointRadius * 0.6) {
      system.onCheckpoint();
      return;
    }
    waiting = game.player.isDead || position.distanceTo(game.player.position) > EscortConfig.followRange;
    if (!waiting) {
      final dir = toTarget / dist;
      if (_sidestep > 0) {
        // Walk around whatever is blocking the way.
        _sidestep -= dt;
        dir.setValues(dir.x * 0.3 - dir.y * _sideSign, dir.y * 0.3 + dir.x * _sideSign);
        dir.normalize();
      }
      position.addScaled(dir, EscortConfig.npcSpeed * dt);
      if (dir.x.abs() > 0.2) _faceDir = dir.x > 0 ? 1 : -1;
    }
    game.obstacles?.pushOut(position, EscortConfig.npcRadius);
    position.x = position.x.clamp(WorldConfig.wallInset + 20, WorldConfig.width - WorldConfig.wallInset - 20);
    position.y = position.y.clamp(WorldConfig.wallInset + 20, WorldConfig.height - WorldConfig.wallInset - 20);

    final moved = position.distanceTo(_last);
    _last.setFrom(position);
    _speedNow = dt > 0 ? moved / dt : 0;
    _walk += moved / 14;
    if (!waiting && _sidestep <= 0) {
      _stuckTimer = moved < EscortConfig.npcSpeed * dt * 0.3 ? _stuckTimer + dt : 0;
      if (_stuckTimer > 0.5) {
        _stuckTimer = 0;
        _sidestep = 0.9;
        _sideSign = -_sideSign;
      }
    }
    _takeDamage(dt);
  }

  void _takeDamage(double dt) {
    var dps = 0.0;
    for (final h in game.grid.query(position.x, position.y, EscortConfig.npcRadius + 50)) {
      if (h.dead || h.isDecoy) continue;
      if (h.position.distanceTo(position) > EscortConfig.npcRadius + h.radius + 4) continue;
      dps += h is Enemy ? h.damage * 0.8 : 30;
    }
    if (dps <= 0) return;
    health -= dps * dt;
    _hurt = 0.7;
    if (health <= 0) {
      health = 0;
      dead = true;
      game.effects.blood(position.x, position.y - 30, const Color(0xFF8A0A1A), amount: 24, force: 220);
      system.onNpcDown();
    }
  }

  @override
  void render(Canvas canvas) {}

  @override
  void paintSprite(Canvas canvas) {
    canvas.save();
    canvas.translate(position.x, position.y);
    // Marker ring so the survivor stands out in a crowd.
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 40, height: 18),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Palette.toxin.withValues(alpha: 0.5));
    canvas.save();
    canvas.scale(_faceDir, 1);
    if (dead) canvas.rotate(-math.pi / 2 * 0.9);
    _ink.reset(flash: _hurt);
    final p = _pose
      ..reset()
      ..walk = _walk
      ..stride = (_speedNow / EscortConfig.npcSpeed).clamp(0.0, 1.0)
      ..lean = 0.04;
    p.swingArms(0.6);
    if (waiting && !dead) {
      // Waving the player over.
      p
        ..frontArm = 2.7 + math.sin(_time * 8) * 0.25
        ..frontElbow = -0.3;
    }
    if (_hurt > 0.3) {
      p
        ..frontArm = 2.2
        ..backArm = 2.0
        ..frontElbow = 1.2
        ..backElbow = 1.2;
    }
    Humanoid.paint(canvas, _ink, _look, p);
    canvas.restore();
    if (!dead) {
      const w = 34.0;
      const y = -bodyHeight - 12;
      canvas.drawRect(Rect.fromLTWH(-w / 2, y, w, 4), Paint()..color = const Color(0xAA000000));
      canvas.drawRect(Rect.fromLTWH(-w / 2, y, w * healthFraction, 4), Paint()..color = Palette.toxin);
      if (waiting) {
        final bob = math.sin(_time * 6) * 2;
        final tp = Paint()..color = Palette.amber;
        canvas.drawCircle(Offset(0, y - 12 + bob), 7, tp);
        canvas.drawRect(Rect.fromLTWH(-1.2, y - 16 + bob, 2.4, 5), Paint()..color = const Color(0xFF111111));
        canvas.drawCircle(Offset(0, y - 8.5 + bob), 1.3, Paint()..color = const Color(0xFF111111));
      }
    }
    canvas.restore();
  }
}
