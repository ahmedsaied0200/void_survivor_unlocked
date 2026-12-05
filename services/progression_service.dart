import '../core/config/economy_config.dart';
import '../models/player_profile.dart';
import '../models/statistics_model.dart';

/// Coins, XP and player levels. Mutates the in-memory profile; callers
/// decide when to persist.
class ProgressionService {
  const ProgressionService();

  /// Adds XP and resolves level-ups. Returns the levels reached (may be
  /// several for big rewards). Each level-up grants its coin reward into
  /// [sink] accounting.
  List<int> addXp(PlayerProfile p, int amount, Statistics sink) {
    final reached = <int>[];
    if (amount <= 0) return reached;
    p.xp += amount;
    while (p.level < LevelConfig.maxLevel && p.xp >= LevelConfig.xpToNext(p.level)) {
      p.xp -= LevelConfig.xpToNext(p.level);
      p.level++;
      reached.add(p.level);
      addCoins(p, LevelConfig.levelUpCoins(p.level), sink);
    }
    if (p.level >= LevelConfig.maxLevel) p.xp = 0;
    return reached;
  }

  void addCoins(PlayerProfile p, int amount, Statistics sink) {
    if (amount <= 0) return;
    p.coins += amount;
    sink.totalCoinsEarned += amount;
  }

  /// Returns false (and changes nothing) when the player can't afford it.
  bool spend(PlayerProfile p, int amount) {
    if (amount < 0 || p.coins < amount) return false;
    p.coins -= amount;
    return true;
  }

  double levelProgress(PlayerProfile p) {
    if (p.level >= LevelConfig.maxLevel) return 1;
    return (p.xp / LevelConfig.xpToNext(p.level)).clamp(0, 1);
  }
}
