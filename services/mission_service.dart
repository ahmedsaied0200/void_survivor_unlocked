import 'dart:math' as math;

import '../core/config/challenge_config.dart';
import '../core/config/enemy_config.dart';
import '../core/config/mode_config.dart';
import '../core/config/side_config.dart';
import '../models/game_events.dart';
import '../models/challenge_model.dart';
import '../models/player_profile.dart';
import '../models/statistics_model.dart';
import 'challenge_service.dart';
import 'progression_service.dart';

/// Tuning for the weekly mission chain.
class MissionConfig {
  const MissionConfig._();

  static const int chainLength = 5;

  /// Targets are this much bigger than a daily challenge, growing per step.
  static const double baseScale = 2;
  static const double stepScale = 0.5;

  static int coinsFor(int step) => 200 * (step + 1);
  static int scrapFor(int step) => 10 * (step + 1);
  static int xpFor(int step) => 120 * (step + 1);

  static const int finalCoins = 1500;
  static const int finalScrap = 100;
}

/// What finishing a mission paid.
class MissionReward {
  const MissionReward({required this.mission, required this.step, required this.coins, required this.scrap, required this.chainComplete});
  final ChallengeInstance mission;

  /// 1-based number of the mission finished.
  final int step;
  final int coins;
  final int scrap;
  final bool chainComplete;
}

/// Weekly chain of 5 linked missions: one at a time, each harder, with a
/// big bonus for finishing the chain. Changes every Monday.
class MissionService {
  const MissionService(this.progression);

  final ProgressionService progression;

  /// Starts a fresh chain when the week changed. Returns true if it did.
  bool ensureWeek(PlayerProfile p, DateTime now) {
    final key = ModeConfig.weekKey(now);
    if (p.missions.weekKey == key) return false;
    p.missions = MissionChain(weekKey: key, step: 0, current: generate(p, key, 0));
    return true;
  }

  bool chainDone(PlayerProfile p) => p.missions.step >= MissionConfig.chainLength;

  ChallengeInstance generate(PlayerProfile p, int weekKey, int step) {
    final rnd = math.Random(weekKey * 977 + step * 31 + 5);
    final best = p.stats.highestWave;
    final scale = ChallengeConfig.scale(best) * (MissionConfig.baseScale + step * MissionConfig.stepScale);
    int t(int base) => math.max(1, (base * scale).round());
    final coins = MissionConfig.coinsFor(step), xp = MissionConfig.xpFor(step);
    final id = 'mission_${weekKey}_$step';

    final options = <ChallengeInstance Function()>[
      () => ChallengeInstance(id: id, type: ChallengeType.killAny, target: t(120), coins: coins, xp: xp),
      () => ChallengeInstance(id: id, type: ChallengeType.surviveWaves, target: t(5), coins: coins, xp: xp),
      () => ChallengeInstance(id: id, type: ChallengeType.useGrenades, target: t(3), coins: coins, xp: xp),
      () => ChallengeInstance(id: id, type: ChallengeType.dealDamage, target: t(15000), coins: coins, xp: xp),
      () {
        final kinds = ChallengeConfig.kindTargets.entries.where((e) => EnemyConfig.of(e.key).unlockWave <= math.max(3, best)).toList();
        final k = kinds[rnd.nextInt(kinds.length)];
        return ChallengeInstance(id: id, type: ChallengeType.killKind, enemy: k.key, target: t(k.value), coins: coins, xp: xp);
      },
      () {
        final owned = p.ownedWeapons.toList()..sort((a, b) => a.index.compareTo(b.index));
        final w = owned[rnd.nextInt(owned.length)];
        return ChallengeInstance(id: id, type: ChallengeType.killWithWeapon, weapon: w, target: t(ChallengeConfig.weaponTargets[w]!), coins: coins, xp: xp);
      },
      if (best >= 5) () => ChallengeInstance(id: id, type: ChallengeType.defeatBoss, target: 1 + step ~/ 2, coins: coins, xp: xp),
      if (best >= 9) () => ChallengeInstance(id: id, type: ChallengeType.killHybrids, target: t(5), coins: coins, xp: xp),
    ];
    return options[rnd.nextInt(options.length)]();
  }

  MissionReward? onEvent(PlayerProfile p, GameEvent e, Statistics sink) {
    final c = p.missions.current;
    if (c == null || c.completed) return null;
    return ChallengeService.advance(c, e) ? _check(p, sink) : null;
  }

  MissionReward? addDamage(PlayerProfile p, double amount, Statistics sink) {
    final c = p.missions.current;
    if (c == null || c.completed || c.type != ChallengeType.dealDamage) return null;
    c.progress += amount;
    return _check(p, sink);
  }

  MissionReward? _check(PlayerProfile p, Statistics sink) {
    final m = p.missions;
    final c = m.current!;
    if (c.progress < c.target) return null;
    c
      ..progress = c.target.toDouble()
      ..completed = true;
    final step = m.step;
    var coins = c.coins;
    var scrap = MissionConfig.scrapFor(step);
    m.step++;
    final done = m.step >= MissionConfig.chainLength;
    if (done) {
      coins += MissionConfig.finalCoins;
      scrap += MissionConfig.finalScrap;
      p.keys = (p.keys + KeyConfig.chainKeys).clamp(0, KeyConfig.maxKeys);
      m.current = null;
    } else {
      m.current = generate(p, m.weekKey, m.step);
    }
    progression.addCoins(p, coins, sink);
    progression.addXp(p, c.xp, sink);
    p.scrap += scrap;
    sink.addCounter(StatKeys.missionsCompleted);
    return MissionReward(mission: c, step: step + 1, coins: coins, scrap: scrap, chainComplete: done);
  }
}
