import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../core/config/game_config.dart';
import '../../core/config/view_config.dart';
import '../../core/utils/math_utils.dart';

/// Smooth-follow camera with arena clamping and trauma-based screen shake.
class CameraRig {
  CameraRig(this.camera);

  final CameraComponent camera;
  final Vector2 _focus = Vector2.zero();
  final Vector2 _out = Vector2.zero();
  final math.Random _rnd = math.Random();
  double _trauma = 0;
  Vector2 _screen = Vector2(800, 400);

  void resize(Vector2 screenSize) {
    _screen = screenSize.clone();
    camera.viewfinder.zoom = screenSize.y / WorldConfig.visibleHeight;
  }

  void snapTo(Vector2 target) {
    _focus.setValues(target.x, target.y - ViewConfig.cameraLift);
    _clamp();
    camera.viewfinder.position = _focus.clone();
  }

  /// Adds screen shake (0..1 trauma).
  void shake(double amount) => _trauma = math.min(1, _trauma + amount);

  void update(double dt, Vector2 target) {
    final t = smoothFactor(CameraConfig.followSharpness, dt);
    _focus.x += (target.x - _focus.x) * t;
    _focus.y += (target.y - ViewConfig.cameraLift - _focus.y) * t;
    _clamp();

    var ox = 0.0, oy = 0.0;
    if (_trauma > 0) {
      final s = _trauma * _trauma * CameraConfig.maxShake;
      ox = (_rnd.nextDouble() * 2 - 1) * s;
      oy = (_rnd.nextDouble() * 2 - 1) * s;
      _trauma = math.max(0, _trauma - CameraConfig.shakeDecay * dt * 0.25);
    }
    // The getter returns a copy, so the position must go through the setter.
    _out.setValues(_focus.x + ox, _focus.y + oy);
    camera.viewfinder.position = _out;
  }

  void _clamp() {
    final zoom = camera.viewfinder.zoom;
    final hw = _screen.x / zoom / 2;
    final hh = _screen.y / zoom / 2;
    // Allow a small margin outside the arena so walls are visible.
    const margin = 60.0;
    final minX = hw - margin, maxX = WorldConfig.width - hw + margin;
    final minY = hh - margin, maxY = WorldConfig.height - hh + margin;
    _focus.x = minX > maxX ? WorldConfig.width / 2 : _focus.x.clamp(minX, maxX);
    _focus.y = minY > maxY ? WorldConfig.height / 2 : _focus.y.clamp(minY, maxY);
  }
}
