import '../core/config/mode_config.dart';
import '../models/player_profile.dart';

/// Weekly challenge bookkeeping.
class WeeklyService {
  const WeeklyService();

  /// Resets progress when a new week starts. Returns true if it changed.
  bool ensureWeek(PlayerProfile p, DateTime now) {
    final key = ModeConfig.weekKey(now);
    if (p.weeklyKey == key) return false;
    p.weeklyKey = key;
    p.weeklyBest = 0;
    p.weeklyClaimed = false;
    return true;
  }

  /// Stores a weekly run result. Returns the bonus coins earned (0 if the
  /// target was missed or already rewarded). The caller adds the coins.
  int recordRun(PlayerProfile p, int weekKey, int wave) {
    if (p.weeklyKey != weekKey) {
      // The week rolled over mid-run: the result belongs to the old week.
      return 0;
    }
    if (wave > p.weeklyBest) p.weeklyBest = wave;
    if (!p.weeklyClaimed && wave >= ModeConfig.weeklyTargetWave) {
      p.weeklyClaimed = true;
      return ModeConfig.weeklyRewardCoins;
    }
    return 0;
  }
}
