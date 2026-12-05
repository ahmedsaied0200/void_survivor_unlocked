import 'dart:ui';

import 'controls_layout.dart';
import 'input_state.dart';

enum _PointerRole { joystick, fire, grenade, reload, weapon, pause, none }

/// Pure-Dart multi-touch router. Each pointer is assigned one role on
/// pointer-down and keeps it until released, so a thumb sliding off the fire
/// button keeps firing and the joystick never gets stolen by another finger.
class TouchControls {
  TouchControls(this.input);

  final InputState input;
  ControlsLayout layout = ControlsLayout.compute(const Size(800, 400));

  final Map<int, _PointerRole> _roles = {};

  /// Visual state read by the HUD.
  bool joystickActive = false;
  Offset joystickOrigin = Offset.zero;
  Offset joystickKnob = Offset.zero;
  bool firePressed = false;
  double grenadeFlash = 0;
  double reloadFlash = 0;
  double weaponFlash = 0;

  /// Set by the pause button; consumed by the game.
  bool pauseRequested = false;

  /// Player customisation (shared with the settings, may change mid-run).
  ControlsCustom custom = ControlsCustom();
  int _revision = -1;
  Size _screen = const Size(800, 400);

  void resize(Size screen) {
    _screen = screen;
    _revision = custom.revision;
    layout = ControlsLayout.compute(screen, custom: custom);
  }

  void pointerDown(int pointer, Offset p) {
    final role = _resolveRole(p);
    _roles[pointer] = role;
    switch (role) {
      case _PointerRole.joystick:
        joystickActive = true;
        joystickOrigin = p;
        joystickKnob = p;
        input.touchMove.setZero();
      case _PointerRole.fire:
        firePressed = true;
        input.touchFireHeld = true;
      case _PointerRole.grenade:
        grenadeFlash = 1;
        input.requestGrenade();
      case _PointerRole.reload:
        reloadFlash = 1;
        input.requestReload();
      case _PointerRole.weapon:
        weaponFlash = 1;
        input.requestWeaponCycle();
      case _PointerRole.pause:
        pauseRequested = true;
      case _PointerRole.none:
        break;
    }
  }

  void pointerMove(int pointer, Offset p) {
    if (_roles[pointer] != _PointerRole.joystick) return;
    final r = layout.joystickRadius;
    var delta = p - joystickOrigin;
    final dist = delta.distance;
    if (dist > r) {
      // Drag the joystick base along so it never feels "stuck".
      final overshoot = delta / dist * (dist - r);
      joystickOrigin += overshoot;
      delta = p - joystickOrigin;
    }
    joystickKnob = joystickOrigin + delta;
    final dead = r * 0.08;
    if (delta.distance < dead) {
      input.touchMove.setZero();
    } else {
      input.touchMove.setValues(delta.dx / r, delta.dy / r);
      if (input.touchMove.length2 > 1) input.touchMove.normalize();
    }
  }

  void pointerUp(int pointer) {
    final role = _roles.remove(pointer);
    if (role == _PointerRole.joystick) {
      joystickActive = false;
      input.touchMove.setZero();
    } else if (role == _PointerRole.fire) {
      if (!_roles.containsValue(_PointerRole.fire)) {
        firePressed = false;
        input.touchFireHeld = false;
      }
    }
  }

  void releaseAll() {
    _roles.clear();
    joystickActive = false;
    firePressed = false;
    input.touchMove.setZero();
    input.touchFireHeld = false;
  }

  void tickVisuals(double dt) {
    if (custom.revision != _revision) resize(_screen);
    grenadeFlash = (grenadeFlash - dt * 4).clamp(0, 1);
    reloadFlash = (reloadFlash - dt * 4).clamp(0, 1);
    weaponFlash = (weaponFlash - dt * 4).clamp(0, 1);
  }

  _PointerRole _resolveRole(Offset p) {
    if (layout.hitPause(p)) return _PointerRole.pause;
    if (layout.hitFire(p)) return _PointerRole.fire;
    if (layout.hitGrenade(p)) return _PointerRole.grenade;
    if (layout.hitReload(p)) return _PointerRole.reload;
    if (layout.hitWeapon(p)) return _PointerRole.weapon;
    if (layout.joystickZone.contains(p) &&
        !_roles.containsValue(_PointerRole.joystick)) {
      return _PointerRole.joystick;
    }
    return _PointerRole.none;
  }
}
