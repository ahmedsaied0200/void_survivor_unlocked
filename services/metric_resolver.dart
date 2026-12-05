import 'dart:math' as math;

import '../core/config/cosmetics_config.dart';
import '../core/config/weapon_config.dart';
import '../models/metric.dart';
import '../models/player_profile.dart';
import '../models/statistics_model.dart';
import '../models/weapon_model.dart';

/// Reads the current value of a [MetricRef] from lifetime stats, the
/// in-progress run delta (optional) and the profile.
class MetricResolver {
  const MetricResolver._();

  static double value(MetricRef ref, PlayerProfile profile, [Statistics? run]) {
    final l = profile.stats;
    double sum(num Function(Statistics s) f) => (f(l) + (run == null ? 0 : f(run))).toDouble();
    double best(String key) => math.max(l.record(key), run?.record(key) ?? 0);
    double fastest(String key) {
      final a = l.record(key), b = run?.record(key) ?? 0;
      if (a == 0) return b;
      if (b == 0) return a;
      return math.min(a, b);
    }

    switch (ref.metric) {
      case Metric.kills:
        return sum((s) => s.totalKills);
      case Metric.killsOfKind:
      case Metric.killsOfHybridKind:
        return sum((s) => s.killsOf(ref.enemy!));
      case Metric.hybridKills:
        return sum((s) => s.totalHybridKills);
      case Metric.wavesCleared:
        return sum((s) => s.totalWavesCleared);
      case Metric.survivalSeconds:
        return sum((s) => s.totalSurvivalSeconds);
      case Metric.bossKills:
        return sum((s) => s.totalBossesDefeated);
      case Metric.bossKillsOfType:
        return sum((s) => s.bossKillsOf(ref.boss!));
      case Metric.weaponKills:
        return sum((s) => s.killsWith(ref.weapon!));
      case Metric.grenadesUsed:
        return sum((s) => s.totalGrenadesUsed);
      case Metric.lowHealthWaveClears:
        return sum((s) => s.lowHealthWaveClears);
      case Metric.flawlessWaveClears:
        return sum((s) => s.flawlessWaveClears);
      case Metric.shieldBreaks:
        return sum((s) => s.shieldBreaks);
      case Metric.damageDealt:
        return sum((s) => s.totalDamageDealt);
      case Metric.coinsEarned:
        return sum((s) => s.totalCoinsEarned);
      case Metric.highestWave:
        return math.max(l.highestWave, run?.highestWave ?? 0).toDouble();
      case Metric.longestRunSeconds:
      case Metric.bestGrenadeMultiKill:
      case Metric.longestNoDamageSeconds:
      case Metric.highestBossCycleDefeated:
        return best(ref.recordKey);
      case Metric.fastestBossKillOfType:
      case Metric.fastestAnyBossKill:
        return fastest(ref.recordKey);
      case Metric.counter:
        return sum((s) => s.counter(ref.key!));
      case Metric.record:
        return best(ref.key!);
      case Metric.playerLevel:
        return profile.level.toDouble();
      case Metric.meleeOwned:
        return profile.ownedMelee.length.toDouble();
      case Metric.cosmeticsOwned:
        // Everything bought or earned beyond the free defaults.
        return CosmeticSlot.values.fold<int>(0, (n, slot) => n + profile.ownedIn(slot).length).toDouble();
      case Metric.companionUpgradeLevels:
        return profile.dogUpgrades.values.fold<int>(0, (a, b) => a + b).toDouble();
      case Metric.loginStreak:
        return profile.loginStreak.toDouble();
      case Metric.weaponsOwned:
        return profile.ownedWeapons.length.toDouble();
      case Metric.maxUpgradeLevel:
        var m = 0;
        for (final w in profile.weaponUpgrades.values) {
          for (final v in w.values) {
            m = math.max(m, v);
          }
        }
        return m.toDouble();
      case Metric.fullyUpgradedWeapons:
        var n = 0;
        for (final id in WeaponId.values) {
          final ups = profile.weaponUpgrades[id];
          if (ups == null) continue;
          if (UpgradeStat.values.every((s) => (ups[s] ?? 0) >= WeaponConfig.maxUpgradeLevel)) n++;
        }
        return n.toDouble();
      case Metric.totalUpgradeLevels:
        var t = 0;
        for (final w in profile.weaponUpgrades.values) {
          for (final v in w.values) {
            t += v;
          }
        }
        return t.toDouble();
    }
  }

  /// Progress fraction 0..1 toward [target].
  static double fraction(MetricRef ref, double value, double target) {
    if (ref.lowerIsBetter) return value > 0 && value <= target ? 1 : 0;
    if (target <= 0) return 1;
    return (value / target).clamp(0, 1);
  }

  static bool reached(MetricRef ref, double value, double target) => fraction(ref, value, target) >= 1;
}
