import '../core/config/dungeon_config.dart';
import '../models/player_profile.dart';
import '../models/statistics_model.dart';
import 'daily_reward_service.dart';
import 'progression_service.dart';

/// Daily dungeon rules: 3 tries a day, and the reward only for winning,
/// once per day.
class DungeonService {
  const DungeonService(this.progression);

  final ProgressionService progression;

  int today(DateTime now) => dayNumber(now);
  DungeonDef dungeonFor(DateTime now) => DungeonConfig.forDay(today(now));

  bool unlocked(PlayerProfile p) => p.stats.highestWave >= DungeonConfig.unlockWave;
  bool cleared(PlayerProfile p, int day) => p.dungeonClearedDay == day;

  int triesLeft(PlayerProfile p, int day) =>
      p.dungeonDay == day ? (DungeonConfig.triesPerDay - p.dungeonTries).clamp(0, DungeonConfig.triesPerDay) : DungeonConfig.triesPerDay;

  bool canPlay(PlayerProfile p, int day) => unlocked(p) && !cleared(p, day) && triesLeft(p, day) > 0;

  /// Uses one of today's tries. False (nothing changes) when none is left.
  bool startAttempt(PlayerProfile p, int day) {
    if (!canPlay(p, day)) return false;
    if (p.dungeonDay != day) {
      p.dungeonDay = day;
      p.dungeonTries = 0;
    }
    p.dungeonTries++;
    return true;
  }

  /// Marks today's dungeon as won and pays out. Returns coins paid (0 when
  /// it was already cleared today).
  int recordClear(PlayerProfile p, int day, Statistics sink) {
    if (cleared(p, day)) return 0;
    p.dungeonClearedDay = day;
    sink.addCounter(StatKeys.dungeonClears);
    progression.addCoins(p, DungeonConfig.rewardCoins, sink);
    return DungeonConfig.rewardCoins;
  }

  /// Time until the dungeon changes (local midnight).
  Duration untilReset(DateTime now) => DateTime(now.year, now.month, now.day + 1).difference(now);
}
