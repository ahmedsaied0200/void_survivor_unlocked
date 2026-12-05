import 'dart:math' as math;

import '../core/config/challenge_config.dart';
import '../core/config/enemy_config.dart';
import '../models/game_events.dart';
import '../models/challenge_model.dart';
import '../models/player_profile.dart';
import '../models/statistics_model.dart';
import 'progression_service.dart';

/// Generates, tracks and rewards the three daily challenges.
class ChallengeService {
  const ChallengeService(this.progression);

  final ProgressionService progression;

  static String dayKey(DateTime now) {
    final l = now.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)}';
  }

  /// Regenerates challenges when the local calendar day changed.
  /// Returns true when a new set was generated.
  bool ensureToday(PlayerProfile p, DateTime now) {
    final key = dayKey(now);
    if (p.daily.dayKey == key && p.daily.challenges.length == ChallengeConfig.perDay) return false;
    p.daily = DailyState(dayKey: key, challenges: generate(p, key));
    return true;
  }

  List<ChallengeInstance> generate(PlayerProfile p, String key) {
    // Stable seed from the day key (String.hashCode is not guaranteed
    // stable across runs).
    var seed = 0x5EED;
    for (final c in key.codeUnits) {
      seed = (seed * 31 + c) & 0x7FFFFFFF;
    }
    final rnd = math.Random(seed);
    final best = p.stats.highestWave;
    final scale = ChallengeConfig.scale(best);
    int scaled(int base) => math.max(1, (base * scale).round());
    int reward(int base) => (base * scale / 10).round() * 10;

    final pool = <ChallengeInstance>[];
    pool.add(ChallengeInstance(id: 'kill_any', type: ChallengeType.killAny, target: scaled(120), coins: reward(150), xp: reward(100)));

    // Only kinds the player can realistically meet.
    final reachable = math.max(3, best);
    for (final e in ChallengeConfig.kindTargets.entries) {
      if (EnemyConfig.of(e.key).unlockWave > reachable) continue;
      pool.add(ChallengeInstance(
          id: 'kill_${e.key.name}',
          type: ChallengeType.killKind,
          enemy: e.key,
          target: scaled(e.value),
          coins: reward(180),
          xp: reward(120)));
    }
    if (best >= 9) {
      pool.add(ChallengeInstance(id: 'kill_hybrids', type: ChallengeType.killHybrids, target: scaled(5), coins: reward(250), xp: reward(160)));
    }
    if (best >= 5) {
      pool.add(ChallengeInstance(id: 'defeat_boss', type: ChallengeType.defeatBoss, target: 1, coins: reward(300), xp: reward(200)));
    }
    pool.add(ChallengeInstance(id: 'survive_waves', type: ChallengeType.surviveWaves, target: scaled(5), coins: reward(160), xp: reward(110)));
    pool.add(ChallengeInstance(id: 'use_grenades', type: ChallengeType.useGrenades, target: 3, coins: reward(120), xp: reward(80)));
    for (final w in p.ownedWeapons) {
      pool.add(ChallengeInstance(
          id: 'weapon_${w.name}',
          type: ChallengeType.killWithWeapon,
          weapon: w,
          target: scaled(ChallengeConfig.weaponTargets[w]!),
          coins: reward(170),
          xp: reward(110)));
    }
    final reachTarget = math.max(5, math.min(best + 2, (best * 0.85).round()));
    pool.add(ChallengeInstance(id: 'reach_wave', type: ChallengeType.reachWave, target: reachTarget, coins: reward(220), xp: reward(150)));
    pool.add(ChallengeInstance(id: 'deal_damage', type: ChallengeType.dealDamage, target: scaled(15000), coins: reward(150), xp: reward(100)));
    pool.add(ChallengeInstance(id: 'grenade_multi', type: ChallengeType.grenadeMultiKill, target: 3, coins: reward(200), xp: reward(130)));

    // Pick 3 with distinct categories where possible, never duplicate ids.
    pool.shuffle(rnd);
    final picked = <ChallengeInstance>[];
    final usedCats = <ChallengeCategory>{};
    for (final c in pool) {
      if (picked.length == ChallengeConfig.perDay) break;
      final cat = ChallengeConfig.categoryOf(c.type);
      if (usedCats.contains(cat)) continue;
      usedCats.add(cat);
      picked.add(c);
    }
    for (final c in pool) {
      if (picked.length == ChallengeConfig.perDay) break;
      if (!picked.any((x) => x.id == c.id)) picked.add(c);
    }
    return picked;
  }

  /// Moves [c] forward for one gameplay event. Returns true if it changed.
  /// Shared by daily challenges and weekly missions.
  static bool advance(ChallengeInstance c, GameEvent e) {
    final before = c.progress;
    switch (c.type) {
      case ChallengeType.killAny:
        if (e is KillEvent && !e.isBoss) c.progress++;
      case ChallengeType.killKind:
        if (e is KillEvent && e.kind == c.enemy) c.progress++;
      case ChallengeType.killHybrids:
        if (e is KillEvent && e.isHybrid) c.progress++;
      case ChallengeType.defeatBoss:
        if (e is BossDefeatedEvent && (c.boss == null || c.boss == e.type)) c.progress++;
      case ChallengeType.surviveWaves:
        if (e is WaveCompletedEvent) c.progress++;
      case ChallengeType.useGrenades:
        if (e is GrenadeExplodedEvent) c.progress++;
      case ChallengeType.killWithWeapon:
        if (e is KillEvent && e.via == DamageVia.weapon && e.weapon == c.weapon) c.progress++;
      case ChallengeType.reachWave:
        if (e is WaveStartedEvent) c.progress = math.max(c.progress, e.wave.toDouble());
      case ChallengeType.grenadeMultiKill:
        if (e is GrenadeExplodedEvent) c.progress = math.max(c.progress, e.kills.toDouble());
      case ChallengeType.dealDamage:
        break; // fed by addDamage
    }
    return c.progress != before;
  }

  /// Applies a gameplay event. Returns challenges completed by it.
  List<ChallengeInstance> onEvent(PlayerProfile p, GameEvent e, Statistics sink) {
    final done = <ChallengeInstance>[];
    for (final c in p.daily.challenges) {
      if (c.completed) continue;
      if (advance(c, e)) _checkComplete(p, c, sink, done);
    }
    return done;
  }

  List<ChallengeInstance> addDamage(PlayerProfile p, double amount, Statistics sink) {
    final done = <ChallengeInstance>[];
    for (final c in p.daily.challenges) {
      if (c.completed || c.type != ChallengeType.dealDamage) continue;
      c.progress += amount;
      _checkComplete(p, c, sink, done);
    }
    return done;
  }

  void _checkComplete(PlayerProfile p, ChallengeInstance c, Statistics sink, List<ChallengeInstance> done) {
    if (c.progress >= c.target) {
      c.progress = c.target.toDouble();
      c.completed = true;
      progression.addCoins(p, c.coins, sink);
      progression.addXp(p, c.xp, sink);
      done.add(c);
    }
  }
}
