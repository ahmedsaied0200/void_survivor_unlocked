import '../core/config/daily_reward_config.dart';
import '../models/player_profile.dart';
import 'progression_service.dart';

/// Local calendar day as a number (days since 1970). Uses the date the
/// player sees on their phone, not UTC.
int dayNumber(DateTime now) => DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ 86400000;

class DailyRewardStatus {
  const DailyRewardStatus({required this.canClaim, required this.dayIndex, required this.streak});

  final bool canClaim;

  /// 0..6: the day on the track that is next (or was just claimed).
  final int dayIndex;
  final int streak;
}

/// Seven-day login reward. One claim per calendar day; skipping a day
/// restarts the track.
class DailyRewardService {
  const DailyRewardService(this.progression);
  final ProgressionService progression;

  DailyRewardStatus status(PlayerProfile p, DateTime now) {
    final today = dayNumber(now);
    if (p.lastClaimDay == today) {
      return DailyRewardStatus(canClaim: false, dayIndex: (p.loginStreak - 1) % DailyRewardConfig.days, streak: p.loginStreak);
    }
    // A clock set backwards never grants a second reward.
    if (p.lastClaimDay > today) {
      return DailyRewardStatus(canClaim: false, dayIndex: (p.loginStreak - 1).clamp(0, 6) % DailyRewardConfig.days, streak: p.loginStreak);
    }
    final next = p.lastClaimDay == today - 1 ? p.loginStreak + 1 : 1;
    return DailyRewardStatus(canClaim: true, dayIndex: (next - 1) % DailyRewardConfig.days, streak: next);
  }

  /// Claims today's reward. Returns `(coins, grenades)` or null if it was
  /// already claimed.
  (int, int)? claim(PlayerProfile p, DateTime now) {
    final s = status(p, now);
    if (!s.canClaim) return null;
    p.loginStreak = s.streak;
    p.lastClaimDay = dayNumber(now);
    final coins = DailyRewardConfig.coins[s.dayIndex];
    progression.addCoins(p, coins, p.stats);
    final want = DailyRewardConfig.grenades[s.dayIndex];
    final room = p.grenadeCapacity - p.grenades;
    final grenades = want < room ? want : (room < 0 ? 0 : room);
    p.grenades += grenades;
    return (coins, grenades);
  }
}
