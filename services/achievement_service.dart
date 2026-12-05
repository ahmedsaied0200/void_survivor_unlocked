import '../core/config/achievement_catalog.dart';
import '../models/achievement_model.dart';
import '../models/player_profile.dart';
import '../models/statistics_model.dart';
import 'metric_resolver.dart';
import 'progression_service.dart';

/// Evaluates achievement conditions and grants rewards exactly once.
class AchievementService {
  const AchievementService(this.progression);

  final ProgressionService progression;

  /// Checks all locked achievements. [run] is the in-progress run delta
  /// (null outside a run). Rewards go to [sink]. Returns new unlocks.
  List<AchievementDef> evaluate(PlayerProfile p, {Statistics? run, required Statistics sink}) {
    final unlocked = <AchievementDef>[];
    // Rewards can grant XP -> level -> unlock level achievements, so loop
    // until stable (bounded).
    for (var pass = 0; pass < 4; pass++) {
      var any = false;
      for (final def in AchievementCatalog.all) {
        final st = p.achievement(def.id);
        if (st.unlocked) continue;
        final v = MetricResolver.value(def.metric, p, run);
        st.progress = def.metric.lowerIsBetter ? v : v.clamp(0, def.target);
        if (MetricResolver.reached(def.metric, v, def.target)) {
          st.unlocked = true;
          st.unlockedAtMs = DateTime.now().millisecondsSinceEpoch;
          progression.addCoins(p, def.coins, sink);
          progression.addXp(p, def.xp, sink);
          unlocked.add(def);
          any = true;
        }
      }
      if (!any) break;
    }
    return unlocked;
  }

  int unlockedCount(PlayerProfile p) =>
      AchievementCatalog.all.where((a) => p.achievements[a.id]?.unlocked ?? false).length;

  double fraction(PlayerProfile p, AchievementDef def) {
    final st = p.achievements[def.id];
    if (st == null) return 0;
    if (st.unlocked) return 1;
    return MetricResolver.fraction(def.metric, st.progress, def.target);
  }
}
