import 'package:flame/components.dart';

/// Single source of truth for player intent for the current frame.
///
/// Written by the touch layer (Flutter `Listener`) and the keyboard handler,
/// read by the game. Keeping input outside the component tree means touch
/// handling never fights the gesture arena and multi-touch is exact.
class InputState {
  /// Joystick movement, length in [0, 1].
  final Vector2 touchMove = Vector2.zero();

  /// Keyboard movement, length in [0, 1].
  final Vector2 keyMove = Vector2.zero();

  bool touchFireHeld = false;
  bool keyFireHeld = false;

  int _grenadeRequests = 0;
  int _reloadRequests = 0;
  int _weaponCycleRequests = 0;

  final Vector2 _combined = Vector2.zero();

  bool get fireHeld => touchFireHeld || keyFireHeld;

  /// Movement vector with diagonal normalization (never longer than 1).
  Vector2 get move {
    _combined
      ..setFrom(touchMove)
      ..add(keyMove);
    if (_combined.length2 > 1) _combined.normalize();
    return _combined;
  }

  void requestGrenade() => _grenadeRequests++;
  void requestReload() => _reloadRequests++;
  void requestWeaponCycle() => _weaponCycleRequests++;

  /// Consumes one pending grenade request.
  bool takeGrenade() {
    if (_grenadeRequests == 0) return false;
    _grenadeRequests = 0;
    return true;
  }

  bool takeReload() {
    if (_reloadRequests == 0) return false;
    _reloadRequests = 0;
    return true;
  }

  bool takeWeaponCycle() {
    if (_weaponCycleRequests == 0) return false;
    _weaponCycleRequests = 0;
    return true;
  }

  void reset() {
    touchMove.setZero();
    keyMove.setZero();
    touchFireHeld = false;
    keyFireHeld = false;
    _grenadeRequests = 0;
    _reloadRequests = 0;
    _weaponCycleRequests = 0;
  }
}
