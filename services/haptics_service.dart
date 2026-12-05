import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/settings_model.dart';

/// Thin wrapper over the platform vibration API. Throttled so rapid fire
/// does not turn into one long buzz, and a no-op on web / in tests.
class HapticsService {
  HapticsService({this.enabled = true});

  final bool enabled;
  GameSettings settings = GameSettings();
  final Stopwatch _clock = Stopwatch()..start();
  int _lastMs = -1000;

  bool get _on => enabled && !kIsWeb && settings.haptics;

  bool _gate(int minGapMs) {
    if (!_on) return false;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastMs < minGapMs) return false;
    _lastMs = now;
    return true;
  }

  void _run(Future<void> Function() f) {
    try {
      f().catchError((Object _) {});
    } catch (_) {
      // Platform channel unavailable: ignore.
    }
  }

  /// Weapon shot / pickup.
  void light() {
    if (_gate(90)) _run(HapticFeedback.lightImpact);
  }

  /// Player hit, perk chosen.
  void medium() {
    if (_gate(60)) _run(HapticFeedback.mediumImpact);
  }

  /// Explosion, boss death, player death.
  void heavy() {
    if (_gate(40)) _run(HapticFeedback.heavyImpact);
  }

  void select() {
    if (_gate(30)) _run(HapticFeedback.selectionClick);
  }
}
