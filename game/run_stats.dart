import 'dart:math' as math;

import '../core/config/ammo_config.dart';
import '../services/mission_service.dart';
import '../core/config/side_config.dart';

import '../models/achievement_model.dart';
import '../models/boss_model.dart';
import '../models/challenge_model.dart';
import '../models/metric.dart';
import '../models/statistics_model.dart';
import '../core/config/mode_config.dart';
import '../services/game_services.dart';
import 'game_events.dart';
import 'run_setup.dart';

/// Temporary data for one run, kept separate from permanent progression.
///
/// Feeds the run delta [Statistics] from gameplay events, forwards events to
/// daily challenges, periodically evaluates achievements, and merges into
/// the permanent profile when the run ends.
class RunStats {
  RunStats(this.services, {this.setup = const RunSetup()})
      : previousBestWave = services.profile.stats.highestWave;

  final GameServices services;
  final RunSetup setup;

  /// Camp scrap earned this run (banked in [finalize], kept on death).
  int scrapEarned = 0;

  /// Crate keys found this run (banked in [finalize]).
  int keysEarned = 0;

  /// Coins granted for hitting the weekly target this run (0 = none).
  int weeklyReward = 0;

  /// Best wave before this run (for "new record" on the summary).
  final int previousBestWave;
  final Statistics delta = Statistics();

  double elapsed = 0;

  /// All coins earned this run: kills, wave clears, level-ups, achievement
  /// and challenge rewards.
  int get coinsEarned => delta.totalCoinsEarned;
  int xpEarned = 0;
  int normalKills = 0;
  int hybridKills = 0;
  int bossesDefeated = 0;
  int shotsFired = 0;
  int grenadesUsed = 0;
  int finalWave = 0;
  int perksTaken = 0;
  int bestStreak = 0;
  int barrelsExploded = 0;
  final List<AchievementDef> achievementsUnlocked = [];
  final List<ChallengeInstance> challengesCompleted = [];
  final List<int> levelsGained = [];

  /// Key of the "longest kill streak" record in [Statistics.records].
  static const String bestStreakKey = StatKeys.bestKillStreak;

  /// Key of the best wave reached in a mode.
  static String modeBestKey(GameMode m) => StatKeys.modeBestWave(m.name);

  bool _dirty = false;
  double _checkTimer = 0;
  bool finalized = false;

  /// Callbacks for HUD toasts.
  void Function(AchievementDef a)? onAchievement;
  void Function(ChallengeInstance c)? onChallenge;
  void Function(int level)? onLevelUp;
  void Function(BossType boss)? onTrophy;

  /// Bosses defeated for the first time this run (their trophies unlock).
  final List<BossType> trophiesEarned = [];

  void addCoins(int amount) {
    if (amount <= 0) return;
    services.progression.addCoins(services.profile, amount, delta);
  }

  void addXp(int amount) {
    if (amount <= 0) return;
    xpEarned += amount;
    final levels = services.progression.addXp(services.profile, amount, delta);
    for (final l in levels) {
      levelsGained.add(l);
      onLevelUp?.call(l);
    }
    if (levels.isNotEmpty) _dirty = true;
  }

  void addDamageDealt(double amount) {
    delta.totalDamageDealt += amount;
    _handleChallenges(services.challenges.addDamage(services.profile, amount, delta));
    _handleMission(services.missions.addDamage(services.profile, amount, delta));
    _dirty = true;
  }

  void addDamageReceived(double amount) => delta.totalDamageReceived += amount;

  void onEvent(GameEvent e) {
    switch (e) {
      case KillEvent():
        if (e.isBoss) {
          // Counted in BossDefeatedEvent.
        } else {
          delta.totalKills++;
          final k = e.kind;
          if (k != null) delta.enemyKills[k] = (delta.enemyKills[k] ?? 0) + 1;
          if (e.isElite) delta.addCounter(StatKeys.eliteKills);
          if (e.via == DamageVia.melee) delta.addCounter(StatKeys.meleeKills);
          if (e.via == DamageVia.companion) delta.addCounter(StatKeys.companionKills);
          if (e.isHybrid) {
            delta.totalHybridKills++;
            hybridKills++;
          } else {
            normalKills++;
          }
          if (e.weapon != null && e.via == DamageVia.weapon) {
            delta.weaponKills[e.weapon!] = (delta.weaponKills[e.weapon!] ?? 0) + 1;
          }
        }
      case GrenadeExplodedEvent():
        delta.totalGrenadesUsed++;
        grenadesUsed++;
        delta.recordMax(const MetricRef(Metric.bestGrenadeMultiKill).recordKey, e.kills.toDouble());
      case WaveStartedEvent():
        finalWave = e.wave;
        if (setup.countsForBestWave) delta.highestWave = math.max(delta.highestWave, e.wave);
      case WaveCompletedEvent():
        delta.totalWavesCleared++;
        if (e.endHealthFraction > 0 && e.endHealthFraction < 0.15) delta.lowHealthWaveClears++;
        if (e.wave >= 5 && e.damageTaken <= 0) delta.flawlessWaveClears++;
      case BossDefeatedEvent():
        bossesDefeated++;
        delta.totalBossesDefeated++;
        delta.bossKills[e.type] = (delta.bossKills[e.type] ?? 0) + 1;
        // First time ever: the boss leaves its trophy behind.
        if (services.profile.stats.bossKillsOf(e.type) + delta.bossKillsOf(e.type) == 1) {
          trophiesEarned.add(e.type);
          onTrophy?.call(e.type);
        }
        delta.recordMin(MetricRef(Metric.fastestBossKillOfType, boss: e.type).recordKey, e.fightSeconds);
        delta.recordMin(const MetricRef(Metric.fastestAnyBossKill).recordKey, e.fightSeconds);
        delta.recordMax(const MetricRef(Metric.highestBossCycleDefeated).recordKey, e.cycle.toDouble());
      case NoDamageStreakEvent():
        delta.recordMax(const MetricRef(Metric.longestNoDamageSeconds).recordKey, e.seconds);
      case ShieldBrokenEvent():
        delta.shieldBreaks++;
      case ReloadEvent():
      case LevelUpEvent():
        break;
    }
    _handleChallenges(services.challenges.onEvent(services.profile, e, delta));
    _handleMission(services.missions.onEvent(services.profile, e, delta));
    _dirty = true;
  }

  void _handleMission(MissionReward? r) {
    if (r == null) return;
    missionsCompleted.add(r);
    onMission?.call(r);
  }

  /// Weekly missions finished during this run.
  final List<MissionReward> missionsCompleted = [];
  void Function(MissionReward r)? onMission;

  void _handleChallenges(List<ChallengeInstance> done) {
    for (final c in done) {
      challengesCompleted.add(c);
      onChallenge?.call(c);
    }
  }

  void tick(double dt, {required bool combatActive}) {
    elapsed += dt;
    delta.totalSurvivalSeconds += dt;
    delta.recordMax(const MetricRef(Metric.longestRunSeconds).recordKey, elapsed);
    _checkTimer -= dt;
    if (_dirty && _checkTimer <= 0) {
      _checkTimer = 0.5;
      _dirty = false;
      _evaluateAchievements(run: delta);
    }
  }

  void _evaluateAchievements({Statistics? run}) {
    final sink = run ?? services.profile.stats;
    final unlocked = services.achievements.evaluate(services.profile, run: run, sink: sink);
    for (final a in unlocked) {
      achievementsUnlocked.add(a);
      if (!finalized) onAchievement?.call(a);
    }
  }

  /// Merges run data into permanent progression and saves. Idempotent.
  Future<void> finalize({required int grenadesLeft, bool victory = false, AmmoType? ammoType, int ammoLeft = 0}) async {
    if (finalized) return;
    finalized = true;
    final p = services.profile;
    delta.totalRuns = 1;
    delta.totalDeaths = victory ? 0 : 1;
    if (setup.countsForBestWave) delta.highestWave = math.max(delta.highestWave, finalWave);
    delta.recordMax(bestStreakKey, bestStreak.toDouble());
    if (setup.recordsModeBest) delta.recordMax(modeBestKey(setup.mode), finalWave.toDouble());
    if (setup.countsForBestWave) delta.recordMax(StatKeys.mapBestWave(setup.map.name), finalWave.toDouble());
    if (setup.mode == GameMode.weekly) {
      weeklyReward = services.weekly.recordRun(p, setup.weekKey, finalWave);
      if (weeklyReward > 0) {
        services.progression.addCoins(p, weeklyReward, delta);
        delta.addCounter(StatKeys.weeklyBonuses);
      }
    }
    p.stats.mergeFrom(delta);
    p.grenades = grenadesLeft.clamp(0, p.grenadeCapacity);
    p.scrap += scrapEarned;
    p.keys = (p.keys + keysEarned).clamp(0, KeyConfig.maxKeys);
    final loaded = ammoType;
    if (loaded != null) {
      if (ammoLeft > 0) {
        p.ammo[loaded] = ammoLeft.clamp(0, AmmoConfig.maxStock);
      } else {
        p.ammo.remove(loaded);
      }
    }
    // Death destroys the shield; it must be purchased again.
    if (setup.usesShield && !victory) p.shieldOwned = false;
    _evaluateAchievements();
    await services.storage.save(p);
    services.notify();
  }
}
