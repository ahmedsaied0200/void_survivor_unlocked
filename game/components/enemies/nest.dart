import 'dart:math' as math;
import 'dart:ui';

import '../../../core/config/story_config.dart';
import '../../render/ink.dart';
import 'hostile.dart';

/// A pulsing flesh hive that keeps birthing infected until it is
/// destroyed. Stationary; only used by story stages.
class Nest extends Hostile {
  Nest({required this.wave, super.position})
      : super(
          maxHealth: StoryConfig.nestHealth * (1 + StoryConfig.nestHealthPerWave * (wave - 1)),
          radius: StoryConfig.nestRadius,
        ) {
    countsForWave = false;
    mass = 1e6;
  }

  final int wave;
  double _spawn = 1.5;
  double _time = 0;

  /// Infected born so far (for tests).
  int births = 0;

  static final Ink _ink = Ink();

  @override
  bool get stationary => true;

  @override
  int get coinReward => 40;
  @override
  int get xpReward => 30;

  @override
  double get spriteHeight => radius * 1.6;

  @override
  double get deathDuration => 0.6;

  @override
  void tick(double dt) {
    _time += dt;
    _spawn -= dt;
    if (_spawn > 0) return;
    _spawn = StoryConfig.nestSpawnEvery;
    if (game.hostiles.length >= StoryConfig.nestSpawnCap) return;
    final a = math.Random().nextDouble() * math.pi * 2;
    final at = position.clone()
      ..x += math.cos(a) * radius * 1.4
      ..y += math.sin(a) * radius * 0.9;
    final e = game.spawner.spawn(game.spawner.pickKind(wave), wave, at: at);
    e
      ..countsForWave = false
      ..summoned = true;
    births++;
    game.effects.blood(at.x, at.y - 6, const Color(0xFF6E1E2A), amount: 6, force: 90);
  }

  @override
  void onDeath({required bool silent}) {
    if (silent) return;
    game.effects.deathBurst(position.x, position.y, radius * 1.6, const Color(0xFF7A2A36), const Color(0xFFB0485A), lift: 12);
    game.effects.blood(position.x, position.y - 10, const Color(0xFF6E1E2A), amount: 24, force: 220);
    game.cameraRig.shake(0.25);
  }

  @override
  void paintSprite(Canvas c) {
    final fade = dead ? (1 - deathTimer / deathDuration).clamp(0.0, 1.0) : 1.0;
    _ink
      ..alpha = fade
      ..flash = hitFlash
      ..flashColor = const Color(0xFFFFFFFF);
    c.save();
    c.translate(position.x, position.y);
    if (dead) c.scale(1 + (1 - fade) * 0.4, fade);
    final r = radius;
    final beat = 1 + math.sin(_time * 4) * 0.05 + (_spawn < 0.4 ? (0.4 - _spawn) * 0.3 : 0);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 3, height: r * 1.1), _ink.f(const Color(0x77000000)));
    // Creeping flesh around the base.
    for (var i = 0; i < 7; i++) {
      final a = i * math.pi * 2 / 7 + 0.3;
      final len = r * (1.3 + 0.25 * math.sin(_time * 1.5 + i));
      c.drawLine(Offset.zero, Offset(math.cos(a) * len, math.sin(a) * len * 0.4), _ink.s(const Color(0xFF5A1E28), 5));
    }
    // Main mound.
    final body = Rect.fromCenter(center: Offset(0, -r * 0.55 * beat), width: r * 2.2 * beat, height: r * 1.5 * beat);
    c.drawOval(body, _ink.f(const Color(0xFF6E2834)));
    c.drawOval(Rect.fromLTWH(body.left + r * 0.3, body.top + r * 0.1, body.width * 0.5, body.height * 0.35), _ink.f(const Color(0xFF9A4A58), 0.7));
    // Glowing sacs.
    for (var i = 0; i < 4; i++) {
      final p = Offset(math.cos(i * 1.7) * r * 0.6, -r * (0.45 + 0.25 * math.sin(i * 2.3)));
      final s = r * (0.22 + 0.06 * math.sin(_time * 3 + i));
      c.drawCircle(p, s * 1.6, _ink.g(const Color(0xFFD9E04A), 0.35));
      c.drawCircle(p, s, _ink.f(const Color(0xFFC8D04A)));
    }
    // Mouth that opens before a birth.
    final open = _spawn < 0.6 ? (0.6 - _spawn) / 0.6 : 0.0;
    c.drawOval(Rect.fromCenter(center: Offset(0, -r * 1.05), width: r * 0.6, height: r * (0.12 + open * 0.35)), _ink.f(const Color(0xFF200608)));
    c.restore();
    // Health bar.
    if (!dead && health < maxHealth) {
      final w = r * 2.2;
      c.drawRect(Rect.fromLTWH(position.x - w / 2, position.y - r * 2.1, w, 4), _ink.f(const Color(0xAA000000)));
      c.drawRect(Rect.fromLTWH(position.x - w / 2, position.y - r * 2.1, w * healthFraction, 4), _ink.f(const Color(0xFFC0342C)));
    }
    _ink
      ..alpha = 1
      ..flash = 0;
  }
}
