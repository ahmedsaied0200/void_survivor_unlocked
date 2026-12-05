import '../../services/audio_service.dart';
import '../systems/wave_manager.dart';
import '../void_survivor_game.dart';

/// Picks the in-game music from what is happening: calm between waves,
/// the battle loop in a normal fight, the intense loop when the infected
/// crowd the player or in special waves, and the boss theme.
class MusicDirector {
  MusicDirector(this.game);

  final VoidSurvivorGame game;

  /// Infected within this distance count toward the crowd.
  static const double crowdRange = 450;

  /// This many close infected switch to the intense track.
  static const int crowdIntense = 10;

  /// A track plays at least this long before another (except the boss).
  static const double minHold = 6;

  double _check = 0;
  double _held = 99;
  String? current;

  String pick() {
    final w = game.waves;
    if (w.boss != null || w.secretBoss != null) return AudioService.bossMusic;
    if (w.phase == WavePhase.intermission || w.phase == WavePhase.cleared) return AudioService.calmMusic;
    if (w.special != null) return AudioService.intenseMusic;
    final p = game.player.position;
    var near = 0;
    for (final h in game.hostiles) {
      if (!h.dead && h.position.distanceToSquared(p) < crowdRange * crowdRange) near++;
    }
    return near >= crowdIntense ? AudioService.intenseMusic : AudioService.battleMusic;
  }

  void update(double dt) {
    _held += dt;
    _check -= dt;
    if (_check > 0) return;
    _check = 0.5;
    final want = pick();
    if (want == current) return;
    if (want != AudioService.bossMusic && _held < minHold) return;
    current = want;
    _held = 0;
    game.audio.crossfadeTo(want);
  }
}
