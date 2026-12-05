import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/theme/palette.dart';
import '../../core/utils/math_utils.dart';
import '../void_survivor_game.dart';

enum TelegraphShape { circle, line }

/// A visible attack warning. When it completes, [onComplete] fires (usually
/// dealing damage). Cancelling removes it without firing (e.g. the owner died).
class Telegraph {
  Telegraph({
    required this.shape,
    required this.x,
    required this.y,
    required this.duration,
    required this.color,
    this.radius = 0,
    this.angle = 0,
    this.length = 0,
    this.width = 0,
    this.onComplete,
    this.owner,
  });

  final TelegraphShape shape;
  double x, y;
  final double radius;
  double angle;
  final double length;
  final double width;
  final double duration;
  final Color color;
  final void Function(Telegraph t)? onComplete;

  /// Cancelled automatically when the owner dies.
  final Object? owner;
  double elapsed = 0;
  bool cancelled = false;

  double get progress => (elapsed / duration).clamp(0, 1);
}

/// Damaging ground area (toxic puddles, corrupted ground, void explosion
/// residue). Damage is applied in ticks so overlapping zones stay fair.
class DamageZone {
  DamageZone({
    required this.x,
    required this.y,
    required this.radius,
    required this.dps,
    required this.duration,
    required this.color,
    this.permanent = false,
  });

  /// Part of the map (hospital spills): never expires or gets recycled.
  final bool permanent;
  final double x, y, radius, dps, duration;
  final Color color;
  double elapsed = 0;
  double get life => 1 - (elapsed / duration).clamp(0, 1);
}

/// Expanding ring the player has to avoid (shockwave / void slam).
class ShockRing {
  ShockRing({
    required this.x,
    required this.y,
    required this.maxRadius,
    required this.speed,
    required this.damage,
    required this.color,
    this.thickness = 22,
    this.radius = 10,
  });

  final double x, y, maxRadius, speed, damage, thickness;
  final Color color;
  double radius;
  bool hitPlayer = false;
}

/// Active damaging beam (Void Titan energy beam).
class Beam {
  Beam({
    required this.x,
    required this.y,
    required this.angle,
    required this.length,
    required this.width,
    required this.dps,
    required this.duration,
    required this.color,
    this.owner,
  });

  double x, y, angle;
  final double length, width, dps, duration;
  final Color color;
  final Object? owner;
  double elapsed = 0;
}

class HazardSystem extends Component with HasGameReference<VoidSurvivorGame> {
  HazardSystem() : super(priority: 5);

  final List<Telegraph> telegraphs = [];
  final List<DamageZone> zones = [];
  final List<ShockRing> rings = [];
  final List<Beam> beams = [];

  static const int maxZones = 40;
  static const double _zoneTick = 0.25;
  double _zoneTimer = 0;
  double _time = 0;

  final Paint _fill = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;
  final Paint _glow = Paint()
    ..style = PaintingStyle.stroke
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

  Telegraph addTelegraph(Telegraph t) {
    telegraphs.add(t);
    return t;
  }

  void addZone(DamageZone z) {
    if (zones.length >= maxZones) {
      final i = zones.indexWhere((e) => !e.permanent);
      if (i >= 0) zones.removeAt(i);
    }
    zones.add(z);
  }

  void addRing(ShockRing r) => rings.add(r);
  Beam addBeam(Beam b) {
    beams.add(b);
    return b;
  }

  void cancelOwnedBy(Object owner) {
    for (final t in telegraphs) {
      if (identical(t.owner, owner)) t.cancelled = true;
    }
    beams.removeWhere((b) => identical(b.owner, owner));
  }

  void clear() {
    telegraphs.clear();
    zones.clear();
    rings.clear();
    beams.clear();
  }

  @override
  void update(double dt) {
    _time += dt;
    final player = game.player;
    final px = player.position.x, py = player.position.y;

    // Telegraphs (iterate over a snapshot length: callbacks may add more).
    for (var i = telegraphs.length - 1; i >= 0; i--) {
      final t = telegraphs[i];
      if (t.cancelled) {
        telegraphs.removeAt(i);
        continue;
      }
      t.elapsed += dt;
      if (t.elapsed >= t.duration) {
        telegraphs.removeAt(i);
        t.onComplete?.call(t);
      }
    }

    // Zones: tick damage.
    _zoneTimer += dt;
    final tick = _zoneTimer >= _zoneTick;
    if (tick) _zoneTimer -= _zoneTick;
    for (var i = zones.length - 1; i >= 0; i--) {
      final z = zones[i];
      z.elapsed += dt;
      if (!z.permanent && z.elapsed >= z.duration) {
        zones.removeAt(i);
        continue;
      }
      if (tick && !player.isDead) {
        final rr = z.radius + player.radius * 0.5;
        if (dist2(px, py, z.x, z.y) < rr * rr) {
          player.takeDamage(z.dps * _zoneTick, ignoreInvulnerability: true);
        }
      }
    }

    // Rings: damage once when the band passes over the player.
    for (var i = rings.length - 1; i >= 0; i--) {
      final r = rings[i];
      r.radius += r.speed * dt;
      if (r.radius >= r.maxRadius) {
        rings.removeAt(i);
        continue;
      }
      if (!r.hitPlayer && !player.isDead && r.radius > 0) {
        final d = math.sqrt(dist2(px, py, r.x, r.y));
        if ((d - r.radius).abs() < r.thickness / 2 + player.radius * 0.6) {
          r.hitPlayer = true;
          player.takeDamage(r.damage);
          game.cameraRig.shake(0.25);
        }
      }
    }

    // Beams: continuous damage along the segment.
    for (var i = beams.length - 1; i >= 0; i--) {
      final b = beams[i];
      b.elapsed += dt;
      if (b.elapsed >= b.duration) {
        beams.removeAt(i);
        continue;
      }
      if (!player.isDead) {
        final ex = b.x + math.cos(b.angle) * b.length;
        final ey = b.y + math.sin(b.angle) * b.length;
        final hw = b.width / 2 + player.radius * 0.5;
        if (pointSegmentDist2(px, py, b.x, b.y, ex, ey) < hw * hw) {
          player.takeDamage(b.dps * dt, ignoreInvulnerability: true);
        }
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final view = game.camera.visibleWorldRect.inflate(200);

    for (final z in zones) {
      if (!view.contains(Offset(z.x, z.y))) continue;
      final fadeIn = math.min(1.0, z.elapsed * 4);
      final a = fadeIn * math.min(1.0, z.life * 3);
      final wobble = 1 + math.sin(_time * 4 + z.x) * 0.04;
      _fill.color = z.color.withValues(alpha: 0.22 * a);
      canvas.drawCircle(Offset(z.x, z.y), z.radius * wobble, _fill);
      _fill.color = z.color.withValues(alpha: 0.18 * a);
      canvas.drawCircle(Offset(z.x, z.y), z.radius * 0.6 * wobble, _fill);
      _stroke
        ..color = z.color.withValues(alpha: 0.5 * a)
        ..strokeWidth = 2;
      canvas.drawCircle(Offset(z.x, z.y), z.radius * wobble, _stroke);
      // Bubbles.
      for (var k = 0; k < 3; k++) {
        final ang = _time * (0.8 + k * 0.3) + k * 2.1 + z.y;
        final rr = z.radius * (0.25 + 0.2 * k);
        _fill.color = z.color.withValues(alpha: 0.45 * a);
        canvas.drawCircle(Offset(z.x + math.cos(ang) * rr, z.y + math.sin(ang) * rr), 2.5 + k.toDouble(), _fill);
      }
    }

    for (final t in telegraphs) {
      final p = t.progress;
      final blink = 0.65 + 0.35 * math.sin(_time * (10 + p * 20));
      switch (t.shape) {
        case TelegraphShape.circle:
          _fill.color = t.color.withValues(alpha: 0.10 + 0.12 * p);
          canvas.drawCircle(Offset(t.x, t.y), t.radius, _fill);
          _fill.color = t.color.withValues(alpha: 0.28 * blink);
          canvas.drawCircle(Offset(t.x, t.y), t.radius * p, _fill);
          _stroke
            ..color = t.color.withValues(alpha: 0.85 * blink)
            ..strokeWidth = 2.5;
          canvas.drawCircle(Offset(t.x, t.y), t.radius, _stroke);
        case TelegraphShape.line:
          canvas.save();
          canvas.translate(t.x, t.y);
          canvas.rotate(t.angle);
          final rect = Rect.fromLTWH(0, -t.width / 2, t.length, t.width);
          _fill.color = t.color.withValues(alpha: 0.10 + 0.15 * p);
          canvas.drawRect(rect, _fill);
          _fill.color = t.color.withValues(alpha: 0.3 * blink);
          canvas.drawRect(Rect.fromLTWH(0, -t.width / 2 * p, t.length, t.width * p), _fill);
          _stroke
            ..color = t.color.withValues(alpha: 0.85 * blink)
            ..strokeWidth = 2;
          canvas.drawRect(rect, _stroke);
          canvas.restore();
      }
    }

    for (final r in rings) {
      if (r.radius <= 0) continue; // staggered rings that haven't started
      final a = 1 - (r.radius / r.maxRadius);
      _glow
        ..color = r.color.withValues(alpha: 0.5 * a + 0.2)
        ..strokeWidth = r.thickness;
      canvas.drawCircle(Offset(r.x, r.y), r.radius, _glow);
      _stroke
        ..color = Palette.white.withValues(alpha: 0.7 * a + 0.2)
        ..strokeWidth = 3;
      canvas.drawCircle(Offset(r.x, r.y), r.radius, _stroke);
    }

    for (final b in beams) {
      final t = b.elapsed / b.duration;
      final pulse = 0.8 + 0.2 * math.sin(_time * 40);
      final w = b.width * (t < 0.1 ? t / 0.1 : (t > 0.85 ? (1 - t) / 0.15 : 1)) * pulse;
      canvas.save();
      canvas.translate(b.x, b.y);
      canvas.rotate(b.angle);
      _fill
        ..color = b.color.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawRect(Rect.fromLTWH(0, -w, b.length, w * 2), _fill);
      _fill
        ..maskFilter = null
        ..color = b.color.withValues(alpha: 0.85);
      canvas.drawRect(Rect.fromLTWH(0, -w / 2, b.length, w), _fill);
      _fill.color = Palette.white.withValues(alpha: 0.9);
      canvas.drawRect(Rect.fromLTWH(0, -w / 6, b.length, w / 3), _fill);
      canvas.restore();
    }
  }
}
