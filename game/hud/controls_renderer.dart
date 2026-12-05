import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextStyle, FontWeight;

import '../../core/theme/palette.dart';
import '../../core/utils/cached_text.dart';
import '../void_survivor_game.dart';

/// Draws the virtual joystick and action buttons using [ControlsLayout],
/// the same layout used for touch hit-testing.
class ControlsRenderer extends Component with HasGameReference<VoidSurvivorGame> {
  ControlsRenderer() : super(priority: 10);

  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;
  final Paint _fill = Paint();
  final Paint _progress = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _icon = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;
  final Paint _iconFill = Paint();

  final CachedText _grenadeCount = CachedText(
      const TextStyle(color: Palette.white, fontSize: 12, fontWeight: FontWeight.w800));
  final CachedText _fireLabel = CachedText(
      const TextStyle(color: Palette.white, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.5));

  double _time = 0;

  @override
  void update(double dt) {
    _time += dt;
    game.touch.tickVisuals(dt);
  }

  @override
  void render(Canvas canvas) {
    final t = game.touch;
    final l = t.layout;
    final u = l.unit;

    // Joystick.
    final origin = t.joystickActive ? t.joystickOrigin : l.joystickRest;
    final knob = t.joystickActive ? t.joystickKnob : l.joystickRest;
    _fill.color = Palette.void2.withValues(alpha: t.joystickActive ? 0.45 : 0.25);
    canvas.drawCircle(origin, l.joystickRadius, _fill);
    _ring
      ..color = Palette.accent.withValues(alpha: t.joystickActive ? 0.7 : 0.3)
      ..strokeWidth = 2.5 * u;
    canvas.drawCircle(origin, l.joystickRadius, _ring);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final p = origin + Offset(math.cos(a), math.sin(a)) * (l.joystickRadius - 10 * u);
      _iconFill.color = Palette.accent.withValues(alpha: 0.35);
      canvas.drawCircle(p, 2.5 * u, _iconFill);
    }
    _fill.color = Palette.accent.withValues(alpha: t.joystickActive ? 0.55 : 0.25);
    canvas.drawCircle(knob, l.joystickKnobRadius, _fill);
    _ring.color = Palette.accent.withValues(alpha: 0.9);
    canvas.drawCircle(knob, l.joystickKnobRadius, _ring);

    final w = game.weapons;

    // Fire button with reload progress ring.
    final fc = l.fireCenter;
    final pressed = t.firePressed || game.input.keyFireHeld;
    _fill.color = (pressed ? Palette.blood : Palette.void2).withValues(alpha: pressed ? 0.55 : 0.4);
    canvas.drawCircle(fc, l.fireRadius, _fill);
    _ring
      ..color = Palette.blood.withValues(alpha: 0.9)
      ..strokeWidth = 3 * u;
    canvas.drawCircle(fc, l.fireRadius, _ring);
    if (w.isReloading) {
      _progress
        ..color = Palette.amber
        ..strokeWidth = 5 * u;
      canvas.drawArc(Rect.fromCircle(center: fc, radius: l.fireRadius + 6 * u), -math.pi / 2,
          math.pi * 2 * w.reloadProgress, false, _progress);
    }
    _drawCrosshair(canvas, fc, l.fireRadius * 0.42, u, pressed);
    _fireLabel.set(w.isReloading ? 'RELOAD' : 'FIRE');
    _fireLabel.paint(canvas, fc + Offset(0, l.fireRadius * 0.62), ax: 0.5, ay: 0.5);

    // Grenade.
    final gc = l.grenadeCenter;
    final hasGrenade = w.grenades > 0;
    _smallButton(canvas, gc, l.grenadeRadius, u, Palette.amber, t.grenadeFlash, enabled: hasGrenade);
    _drawGrenadeIcon(canvas, gc, l.grenadeRadius * 0.5, u, hasGrenade);
    _grenadeCount.set('${w.grenades}');
    final badge = gc + Offset(l.grenadeRadius * 0.72, -l.grenadeRadius * 0.72);
    _fill.color = Palette.void0;
    canvas.drawCircle(badge, 9 * u, _fill);
    _ring
      ..color = Palette.amber
      ..strokeWidth = 1.5 * u;
    canvas.drawCircle(badge, 9 * u, _ring);
    _grenadeCount.paint(canvas, badge, ax: 0.5, ay: 0.5);

    // Reload.
    final rc = l.reloadCenter;
    _smallButton(canvas, rc, l.reloadRadius, u, Palette.accent, t.reloadFlash,
        enabled: !w.isReloading && !w.isMagazineFull);
    _drawReloadIcon(canvas, rc, l.reloadRadius * 0.45, u);

    // Weapon cycle.
    if (w.ownedCount > 1) {
      final wc = l.weaponCenter;
      _smallButton(canvas, wc, l.weaponRadius, u, Palette.steel, t.weaponFlash, enabled: true);
      _drawSwapIcon(canvas, wc, l.weaponRadius * 0.45, u);
    }

    // Pause.
    final pc = l.pauseCenter;
    _fill.color = Palette.void2.withValues(alpha: 0.55);
    canvas.drawCircle(pc, l.pauseRadius, _fill);
    _ring
      ..color = Palette.accent.withValues(alpha: 0.6)
      ..strokeWidth = 2 * u;
    canvas.drawCircle(pc, l.pauseRadius, _ring);
    _iconFill.color = Palette.white;
    final bw = 3.5 * u, bh = 13 * u;
    canvas.drawRect(Rect.fromCenter(center: pc - Offset(4 * u, 0), width: bw, height: bh), _iconFill);
    canvas.drawRect(Rect.fromCenter(center: pc + Offset(4 * u, 0), width: bw, height: bh), _iconFill);
  }

  void _smallButton(Canvas canvas, Offset c, double r, double u, Color color, double flash,
      {required bool enabled}) {
    _fill.color = Color.lerp(Palette.void2, color, 0.15 + flash * 0.5)!
        .withValues(alpha: enabled ? 0.5 : 0.25);
    canvas.drawCircle(c, r, _fill);
    _ring
      ..color = color.withValues(alpha: enabled ? 0.85 : 0.3)
      ..strokeWidth = 2.5 * u;
    canvas.drawCircle(c, r, _ring);
  }

  void _drawCrosshair(Canvas canvas, Offset c, double r, double u, bool pressed) {
    final spin = pressed ? _time * 3 : 0.0;
    _icon
      ..color = Palette.white
      ..strokeWidth = 2.5 * u;
    canvas.drawCircle(c, r * 0.6, _icon);
    for (var i = 0; i < 4; i++) {
      final a = spin + i * math.pi / 2;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * r * 0.85, c + d * r * 1.3, _icon);
    }
    _iconFill.color = Palette.white;
    canvas.drawCircle(c, 2.5 * u, _iconFill);
  }

  void _drawGrenadeIcon(Canvas canvas, Offset c, double r, double u, bool enabled) {
    _iconFill.color = (enabled ? Palette.amber : Palette.textDim).withValues(alpha: 0.95);
    canvas.drawOval(Rect.fromCenter(center: c + Offset(0, r * 0.15), width: r * 1.5, height: r * 1.8), _iconFill);
    _icon
      ..color = Palette.void0
      ..strokeWidth = 1.5 * u;
    canvas.drawLine(c + Offset(-r * 0.7, r * 0.15), c + Offset(r * 0.7, r * 0.15), _icon);
    _iconFill.color = Palette.white;
    canvas.drawRect(Rect.fromCenter(center: c + Offset(0, -r * 0.85), width: r * 0.6, height: r * 0.35), _iconFill);
  }

  void _drawReloadIcon(Canvas canvas, Offset c, double r, double u) {
    _icon
      ..color = Palette.white
      ..strokeWidth = 2.5 * u;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -0.4, math.pi * 1.6, false, _icon);
    final tip = c + Offset(math.cos(-0.4), math.sin(-0.4)) * r;
    canvas.drawLine(tip, tip + Offset(-r * 0.55, -r * 0.1), _icon);
    canvas.drawLine(tip, tip + Offset(r * 0.05, -r * 0.55), _icon);
  }

  void _drawSwapIcon(Canvas canvas, Offset c, double r, double u) {
    _icon
      ..color = Palette.white
      ..strokeWidth = 2.5 * u;
    canvas.drawLine(c + Offset(-r, -r * 0.4), c + Offset(r, -r * 0.4), _icon);
    canvas.drawLine(c + Offset(r, -r * 0.4), c + Offset(r * 0.5, -r * 0.85), _icon);
    canvas.drawLine(c + Offset(r, r * 0.4), c + Offset(-r, r * 0.4), _icon);
    canvas.drawLine(c + Offset(-r, r * 0.4), c + Offset(-r * 0.5, r * 0.85), _icon);
  }
}
