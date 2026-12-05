import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, FontWeight, Shadow;

import '../../core/theme/palette.dart';
import '../../models/settings_model.dart';
import '../world/ground_decals.dart';

enum ParticleShape { dot, spark, smoke, ring, flash, shard, gib }

class _Particle {
  ParticleShape shape = ParticleShape.dot;
  double x = 0, y = 0, vx = 0, vy = 0;
  double life = 0, maxLife = 1;
  double size = 2, grow = 0;
  double drag = 0;
  Color color = Palette.white;
  double rotation = 0, spin = 0;

  /// Height above the ground and its speed (gibs arc and land).
  double z = 0, vz = 0;

  /// Gib kind: 0 arm, 1 leg, 2 head.
  int part = 0;
  Color tip = Palette.blood;
}

class _FloatText {
  final TextPainter painter = TextPainter(textDirection: TextDirection.ltr);
  double x = 0, y = 0, vy = 0;
  double life = 0, maxLife = 1;
  double scale = 1;
}

/// Pooled particle + floating-text system rendered in one component.
///
/// Fixed-size pools mean no allocations during gameplay; when a pool is
/// full new particles are dropped (visual only, never gameplay).
class EffectsSystem extends Component {
  EffectsSystem() : super(priority: 60);

  static const int maxParticles = 700;
  static const int maxTexts = 36;

  final List<_Particle> _pool = List.generate(maxParticles, (_) => _Particle());
  int _active = 0;
  final List<_FloatText> _texts = List.generate(maxTexts, (_) => _FloatText());
  int _activeTexts = 0;

  final math.Random _rnd = math.Random();
  final Paint _paint = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;
  final Paint _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

  /// Global quality scale (performance optimisation hook).
  double density = 1;

  /// Ground decal layer (blood splats, scorch marks), set by the game.
  GroundDecals? decals;

  /// Player setting: how much blood and gore to show.
  GoreLevel gore = GoreLevel.full;

  /// Dust instead of blood when gore is off.
  static const Color _dust = Color(0xFF8A857A);

  int get activeParticles => _active;

  /// Limbs currently on screen (tests).
  int get activeGibs {
    var n = 0;
    for (var i = 0; i < _active; i++) {
      if (_pool[i].shape == ParticleShape.gib) n++;
    }
    return n;
  }

  _Particle? _spawn() {
    if (_active >= maxParticles) return null;
    return _pool[_active++];
  }

  void _emit({
    required ParticleShape shape,
    required double x,
    required double y,
    required double vx,
    required double vy,
    required double life,
    required double size,
    required Color color,
    double grow = 0,
    double drag = 0,
    double spin = 0,
  }) {
    final p = _spawn();
    if (p == null) return;
    p
      ..shape = shape
      ..x = x
      ..y = y
      ..vx = vx
      ..vy = vy
      ..life = life
      ..maxLife = life
      ..size = size
      ..grow = grow
      ..drag = drag
      ..color = color
      ..rotation = _rnd.nextDouble() * math.pi * 2
      ..spin = spin;
  }

  int _count(int n) => math.max(1, (n * density).round());

  double _r(double a, double b) => a + _rnd.nextDouble() * (b - a);

  // ------------------------------------------------------------ presets

  void muzzleFlash(Vector2 at, double angle, Color color, {double scale = 1}) {
    _emit(shape: ParticleShape.flash, x: at.x, y: at.y, vx: 0, vy: 0, life: 0.06, size: 11 * scale, color: color);
    for (var i = 0; i < _count(3); i++) {
      final a = angle + _r(-0.35, 0.35);
      final s = _r(160, 320);
      _emit(
        shape: ParticleShape.spark,
        x: at.x,
        y: at.y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: _r(0.05, 0.12),
        size: 2,
        color: color,
        drag: 6,
      );
    }
  }

  void impact(double x, double y, double angle, Color color) {
    for (var i = 0; i < _count(4); i++) {
      final a = angle + math.pi + _r(-0.9, 0.9);
      final s = _r(80, 220);
      _emit(
        shape: ParticleShape.spark,
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: _r(0.08, 0.18),
        size: 1.8,
        color: color,
        drag: 8,
      );
    }
  }

  void blood(double x, double y, Color color, {int amount = 6, double force = 140}) {
    // Blood reds are toned down or swapped for dust by the gore setting.
    final red = color.r > color.g * 1.6 && color.r > color.b * 1.6;
    if (red && gore != GoreLevel.full) {
      if (gore == GoreLevel.off) color = _dust;
      amount = math.max(1, (amount * (gore == GoreLevel.off ? 0.5 : 0.4)).round());
    }
    for (var i = 0; i < _count(amount); i++) {
      final a = _r(0, math.pi * 2);
      final s = _r(force * 0.3, force);
      _emit(
        shape: ParticleShape.dot,
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: _r(0.25, 0.55),
        size: _r(1.8, 3.8),
        color: color,
        drag: 5,
      );
    }
  }

  /// [lift] raises the spray to body height; the splatter stays on the floor.
  void deathBurst(double x, double y, double radius, Color primary, Color secondary, {double lift = 0}) {
    // Dark blood spray + gore chunks in the creature's own colours, and a
    // permanent splatter left on the ground.
    if (gore != GoreLevel.off) decals?.splat(x, y, radius * (gore == GoreLevel.full ? 1.3 : 0.7));
    y -= lift;
    blood(x, y, const Color(0xFF7A1410), amount: 12, force: 200);
    for (var i = 0; i < _count(5); i++) {
      final a = _r(0, math.pi * 2);
      final s = _r(40, 130);
      _emit(
        shape: ParticleShape.shard,
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: _r(0.35, 0.7),
        size: _r(3, 6),
        color: i.isEven ? primary : const Color(0xFF5A1A14),
        drag: 4,
        spin: _r(-8, 8),
      );
    }
    // Dust puff instead of a glowing ring.
    _emit(shape: ParticleShape.smoke, x: x, y: y, vx: 0, vy: -6, life: 0.5, size: radius * 0.5, grow: radius * 1.5, color: const Color(0xFF5A544A));
  }

  void explosion(double x, double y, double radius, {Color color = Palette.amber, Color core = Palette.white}) {
    decals?.scorch(x, y, radius * 0.45);
    _emit(shape: ParticleShape.flash, x: x, y: y, vx: 0, vy: 0, life: 0.14, size: radius * 0.9, color: core);
    _emit(shape: ParticleShape.ring, x: x, y: y, vx: 0, vy: 0, life: 0.35, size: radius * 0.3, grow: radius * 2.4, color: color);
    for (var i = 0; i < _count(18); i++) {
      final a = _r(0, math.pi * 2);
      final s = _r(radius * 1.2, radius * 3.5);
      _emit(
        shape: ParticleShape.spark,
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: _r(0.2, 0.45),
        size: 2.5,
        color: i.isEven ? color : core,
        drag: 4,
      );
    }
    for (var i = 0; i < _count(10); i++) {
      final a = _r(0, math.pi * 2);
      final s = _r(10, radius * 0.8);
      _emit(
        shape: ParticleShape.smoke,
        x: x + math.cos(a) * radius * 0.3,
        y: y + math.sin(a) * radius * 0.3,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: _r(0.6, 1.1),
        size: _r(radius * 0.2, radius * 0.4),
        grow: radius * 0.5,
        color: const Color(0xFF3A3530),
        drag: 2,
      );
    }
  }

  void toxicSplash(double x, double y, double radius) {
    for (var i = 0; i < _count(10); i++) {
      final a = _r(0, math.pi * 2);
      final s = _r(30, radius * 2.5);
      _emit(
        shape: ParticleShape.dot,
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s,
        life: _r(0.3, 0.6),
        size: _r(2, 4),
        color: Palette.toxin,
        drag: 5,
      );
    }
  }

  void ring(double x, double y, double radius, Color color, {double life = 0.4, double startScale = 0.2}) {
    _emit(
      shape: ParticleShape.ring,
      x: x,
      y: y,
      vx: 0,
      vy: 0,
      life: life,
      size: radius * startScale,
      grow: radius * (1 - startScale) / life,
      color: color,
    );
  }

  void sparkle(double x, double y, Color color, {int amount = 8, double force = 120}) {
    for (var i = 0; i < _count(amount); i++) {
      final a = _r(0, math.pi * 2);
      final s = _r(force * 0.3, force);
      _emit(
        shape: ParticleShape.spark,
        x: x,
        y: y,
        vx: math.cos(a) * s,
        vy: math.sin(a) * s - 30,
        life: _r(0.3, 0.7),
        size: 2,
        color: color,
        drag: 3,
      );
    }
  }

  void ambient(Rect view) {
    final x = _r(view.left, view.right);
    final y = _r(view.top, view.bottom);
    _emit(
      shape: ParticleShape.dot,
      x: x,
      y: y,
      vx: _r(-8, 8),
      vy: _r(-14, -4),
      life: _r(2.5, 4.5),
      size: _r(0.8, 1.8),
      // Drifting dust / ash.
      color: (_rnd.nextBool() ? const Color(0xFFB8B0A0) : const Color(0xFF7A746A)).withValues(alpha: 0.35),
    );
  }

  void text(String text, double x, double y, Color color, {double size = 14, double life = 0.8}) {
    if (_activeTexts >= maxTexts) return;
    final t = _texts[_activeTexts++];
    t.painter
      ..text = TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w900,
          shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 3)],
        ),
      )
      ..layout();
    t
      ..x = x + _r(-6, 6)
      ..y = y
      ..vy = -55
      ..life = life
      ..maxLife = life
      ..scale = 1.35;
  }

  void clear() {
    _active = 0;
    _activeTexts = 0;
  }

  /// Shared random for callers that want effect variety (dismemberment).
  math.Random get random => _rnd;

  /// Severed limbs (and maybe the head) flying off a body. [lift] is the
  /// body height they start from; [skin] colours the limbs. Respects the
  /// gore setting (off: nothing, low: one piece at most).
  void gibs(double x, double y, double lift, Color skin, {int count = 2, bool head = false}) {
    if (gore == GoreLevel.off) return;
    if (gore == GoreLevel.low) {
      count = math.min(1, count);
      head = false;
    }
    for (var i = 0; i < count + (head ? 1 : 0); i++) {
      final p = _spawn();
      if (p == null) return;
      final a = _r(0, math.pi * 2);
      final s = _r(60, 170);
      final isHead = head && i == count;
      p
        ..shape = ParticleShape.gib
        ..x = x
        ..y = y
        ..vx = math.cos(a) * s
        ..vy = math.sin(a) * s * 0.6
        ..z = lift * _r(0.5, 0.9)
        ..vz = _r(120, 260)
        ..life = _r(2.5, 3.5)
        ..maxLife = 3.5
        ..size = isHead ? 6 : _r(9, 13)
        ..grow = 0
        ..drag = 1.5
        ..color = skin
        ..tip = const Color(0xFF7A1410)
        ..part = isHead ? 2 : (i.isEven ? 0 : 1)
        ..rotation = _r(0, math.pi * 2)
        ..spin = _r(-12, 12);
    }
    blood(x, y - lift * 0.6, const Color(0xFF7A1410), amount: 8, force: 160);
  }

  // ------------------------------------------------------------ loop

  @override
  void update(double dt) {
    var i = 0;
    while (i < _active) {
      final p = _pool[i];
      p.life -= dt;
      if (p.life <= 0) {
        // Swap-remove keeps the active range contiguous.
        _active--;
        _pool[i] = _pool[_active];
        _pool[_active] = p;
        continue;
      }
      if (p.drag > 0) {
        final f = math.max(0.0, 1 - p.drag * dt);
        p.vx *= f;
        p.vy *= f;
      }
      if (p.shape == ParticleShape.gib) {
        // Arc through the air, land, stop and leave a small splat.
        if (p.z > 0 || p.vz > 0) {
          p.vz -= 700 * dt;
          p.z += p.vz * dt;
          if (p.z <= 0) {
            p.z = 0;
            p.vz = 0;
            p.vx = 0;
            p.vy = 0;
            p.spin = 0;
            if (gore == GoreLevel.full) decals?.splat(p.x, p.y, 6);
          }
        }
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.size += p.grow * dt;
      p.rotation += p.spin * dt;
      i++;
    }

    var j = 0;
    while (j < _activeTexts) {
      final t = _texts[j];
      t.life -= dt;
      if (t.life <= 0) {
        _activeTexts--;
        _texts[j] = _texts[_activeTexts];
        _texts[_activeTexts] = t;
        continue;
      }
      t.y += t.vy * dt;
      t.vy *= math.max(0.0, 1 - 3 * dt);
      t.scale = math.max(1, t.scale - dt * 3);
      j++;
    }
  }

  @override
  void render(Canvas canvas) {
    for (var i = 0; i < _active; i++) {
      final p = _pool[i];
      final t = p.life / p.maxLife;
      switch (p.shape) {
        case ParticleShape.dot:
          _paint.color = p.color.withValues(alpha: p.color.a * t);
          canvas.drawCircle(Offset(p.x, p.y), p.size, _paint);
        case ParticleShape.spark:
          _stroke
            ..color = p.color.withValues(alpha: t)
            ..strokeWidth = p.size;
          canvas.drawLine(Offset(p.x, p.y), Offset(p.x - p.vx * 0.035, p.y - p.vy * 0.035), _stroke);
        case ParticleShape.smoke:
          _paint.color = p.color.withValues(alpha: 0.55 * t);
          canvas.drawCircle(Offset(p.x, p.y), p.size, _paint);
        case ParticleShape.ring:
          _stroke
            ..color = p.color.withValues(alpha: 0.9 * t)
            ..strokeWidth = 2 + 4 * t;
          canvas.drawCircle(Offset(p.x, p.y), p.size, _stroke);
        case ParticleShape.flash:
          _glow.color = p.color.withValues(alpha: 0.85 * t);
          canvas.drawCircle(Offset(p.x, p.y), p.size * (1.2 - 0.4 * t), _glow);
        case ParticleShape.gib:
          final fade = (p.life / 0.6).clamp(0.0, 1.0);
          canvas.save();
          canvas.translate(p.x, p.y - p.z);
          canvas.rotate(p.rotation);
          if (p.part == 2) {
            _paint.color = p.color.withValues(alpha: fade);
            canvas.drawCircle(Offset.zero, p.size, _paint);
            _paint.color = const Color(0xFF1A1010).withValues(alpha: fade);
            canvas.drawCircle(Offset(p.size * 0.35, -p.size * 0.15), p.size * 0.18, _paint);
            canvas.drawCircle(Offset(p.size * 0.35, p.size * 0.25), p.size * 0.18, _paint);
          } else {
            final w = p.part == 1 ? 3.6 : 3.0;
            _paint.color = p.color.withValues(alpha: fade);
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.size, height: w), Radius.circular(w / 2)), _paint);
            _paint.color = p.tip.withValues(alpha: fade);
            canvas.drawCircle(Offset(-p.size / 2, 0), w * 0.6, _paint);
          }
          canvas.restore();
        case ParticleShape.shard:
          _paint.color = p.color.withValues(alpha: t);
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rotation);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5), _paint);
          canvas.restore();
      }
    }

    for (var i = 0; i < _activeTexts; i++) {
      final t = _texts[i];
      // Shrink out during the last 25% instead of alpha (avoids saveLayer).
      final a = (t.life / t.maxLife).clamp(0.0, 1.0);
      final s = t.scale * (a < 0.25 ? a / 0.25 : 1.0);
      if (s <= 0.02) continue;
      canvas.save();
      canvas.translate(t.x, t.y);
      canvas.scale(s);
      t.painter.paint(canvas, Offset(-t.painter.width / 2, -t.painter.height / 2));
      canvas.restore();
    }
  }
}
