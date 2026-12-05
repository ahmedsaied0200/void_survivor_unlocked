import 'dart:math' as math;
import 'dart:ui';

import '../../models/controls_model.dart';

export '../../models/controls_model.dart';

/// Screen-space layout of on-screen controls, derived from the screen size
/// and the player's customisation.
///
/// Shared by the touch layer (hit testing), the HUD (rendering) and the
/// controls editor, so what the player sees is exactly what responds.
class ControlsLayout {
  ControlsLayout._(this.screen, this.unit, this.custom) {
    final pad = safePad;
    final baseFire = 46 * unit;
    final mirror = custom.leftHanded;
    Offset flip(Offset o) => mirror ? Offset(screen.width - o.dx, o.dy) : o;

    // Default spots (right-handed), mirrored for left-handed play.
    final fire = Offset(screen.width - pad - baseFire * 1.1, screen.height - pad - baseFire * 1.1);
    final defaults = <ControlButton, Offset>{
      ControlButton.fire: fire,
      ControlButton.grenade: fire + Offset(-baseFire * 2.05, baseFire * 0.35),
      ControlButton.reload: fire + Offset(-baseFire * 1.45, -baseFire * 1.55),
      ControlButton.weapon: fire + Offset(baseFire * 0.15, -baseFire * 2.25),
      ControlButton.joystick: Offset(pad + 58 * unit * 1.25, screen.height - pad - 58 * unit * 1.25),
    };
    _defaultFire = flip(fire);
    for (final b in ControlButton.values) {
      final p = custom.of(b);
      _radius[b] = _baseRadius(b) * p.scale;
      final r = _radius[b]!;
      final c = p.moved ? Offset(p.x! * screen.width, p.y! * screen.height) : flip(defaults[b]!);
      // Keep every control fully on screen.
      _center[b] = Offset(
        c.dx.clamp(r, math.max(r, screen.width - r)),
        c.dy.clamp(r, math.max(r, screen.height - r)),
      );
    }
  }

  factory ControlsLayout.compute(Size screen, {ControlsCustom? custom}) {
    // `unit` scales controls with the short side of the screen, clamped so
    // tablets don't get giant buttons and small phones stay usable.
    final shortSide = math.min(screen.width, screen.height);
    final unit = (shortSide / 400).clamp(0.8, 1.6);
    return ControlsLayout._(screen, unit.toDouble(), custom ?? ControlsCustom());
  }

  final Size screen;
  final double unit;
  final ControlsCustom custom;
  final Map<ControlButton, Offset> _center = {};
  final Map<ControlButton, double> _radius = {};
  late final Offset _defaultFire;

  double _baseRadius(ControlButton b) => switch (b) {
        ControlButton.joystick => 58 * unit,
        ControlButton.fire => 46 * unit,
        _ => 27 * unit,
      };

  double get safePad => 18 * unit;
  bool get leftHanded => custom.leftHanded;

  Offset centerOf(ControlButton b) => _center[b]!;
  double radiusOf(ControlButton b) => _radius[b]!;

  /// Joystick: any touch on the movement side (45% of the screen, below the
  /// top HUD) spawns a floating joystick at the touch point.
  Rect get joystickZone => leftHanded
      ? Rect.fromLTRB(screen.width * 0.55, screen.height * 0.22, screen.width, screen.height)
      : Rect.fromLTRB(0, screen.height * 0.22, screen.width * 0.45, screen.height);

  /// Resting joystick position (drawn when not touched).
  Offset get joystickRest => centerOf(ControlButton.joystick);
  double get joystickRadius => radiusOf(ControlButton.joystick);
  double get joystickKnobRadius => joystickRadius * 24 / 58;

  double get fireRadius => radiusOf(ControlButton.fire);
  Offset get fireCenter => centerOf(ControlButton.fire);

  /// Default small-button size (before customisation).
  double get smallButtonRadius => 27 * unit;
  Offset get grenadeCenter => centerOf(ControlButton.grenade);
  double get grenadeRadius => radiusOf(ControlButton.grenade);
  Offset get reloadCenter => centerOf(ControlButton.reload);
  double get reloadRadius => radiusOf(ControlButton.reload);
  Offset get weaponCenter => centerOf(ControlButton.weapon);
  double get weaponRadius => radiusOf(ControlButton.weapon);

  Offset get pauseCenter => Offset(screen.width - safePad - 20 * unit, safePad + 20 * unit);
  double get pauseRadius => 20 * unit;

  /// Right edge of the ammo panel: beside the default fire cluster, on the
  /// inner side, so it never sits under a thumb.
  double get weaponPanelRight => leftHanded
      ? math.min(screen.width - safePad, _defaultFire.dx + 46 * unit * 3.4 + 90 * unit)
      : _defaultFire.dx - 46 * unit * 3.4;

  bool hitFire(Offset p) => (p - fireCenter).distance <= fireRadius * 1.15;
  bool hitGrenade(Offset p) => (p - grenadeCenter).distance <= grenadeRadius * 1.25;
  bool hitReload(Offset p) => (p - reloadCenter).distance <= reloadRadius * 1.25;
  bool hitWeapon(Offset p) => (p - weaponCenter).distance <= weaponRadius * 1.25;
  bool hitPause(Offset p) => (p - pauseCenter).distance <= pauseRadius * 1.5;
}
