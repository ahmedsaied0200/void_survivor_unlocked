import 'dart:math' as math;
import 'dart:ui';

import '../core/config/ammo_config.dart';
import '../core/config/cosmetics_config.dart';
import '../models/player_profile.dart';
import '../models/statistics_model.dart';
import 'progression_service.dart';

enum CrateRewardKind { coins, scrap, ammo, grenades, cosmetic, jackpot }

/// What one crate gave.
class CrateReward {
  const CrateReward(this.kind, this.title, this.detail, this.color, {this.rare = false});
  final CrateRewardKind kind;
  final String title;
  final String detail;
  final Color color;

  /// Shown with a gold flourish.
  final bool rare;
}

/// Supply crates opened with keys earned in play.
class CrateService {
  const CrateService(this.progression);

  final ProgressionService progression;

  /// Relative chance of each reward.
  static const Map<CrateRewardKind, int> weights = {
    CrateRewardKind.coins: 35,
    CrateRewardKind.scrap: 25,
    CrateRewardKind.ammo: 15,
    CrateRewardKind.grenades: 10,
    CrateRewardKind.cosmetic: 10,
    CrateRewardKind.jackpot: 5,
  };

  /// Opens one crate: uses a key and applies the reward. Null when there
  /// is no key.
  CrateReward? open(PlayerProfile p, math.Random rnd) {
    if (p.keys <= 0) return null;
    p.keys--;
    p.stats.addCounter(StatKeys.cratesOpened);
    final total = weights.values.fold(0, (a, b) => a + b);
    var roll = rnd.nextInt(total);
    var kind = CrateRewardKind.coins;
    for (final e in weights.entries) {
      if (roll < e.value) {
        kind = e.key;
        break;
      }
      roll -= e.value;
    }
    return _give(p, kind, rnd);
  }

  CrateReward _give(PlayerProfile p, CrateRewardKind kind, math.Random rnd) {
    switch (kind) {
      case CrateRewardKind.coins:
        final n = 200 + rnd.nextInt(9) * 50;
        progression.addCoins(p, n, p.stats);
        return CrateReward(kind, '$n COINS', 'Spend them in the armory', const Color(0xFFD4AE45));
      case CrateRewardKind.scrap:
        final n = 15 + rnd.nextInt(6) * 5;
        p.scrap += n;
        return CrateReward(kind, '$n SCRAP', 'Upgrade your camp buildings', const Color(0xFFB8C4CC));
      case CrateRewardKind.ammo:
        final t = AmmoType.values[rnd.nextInt(AmmoType.values.length)];
        final d = AmmoConfig.of(t);
        p.ammo[t] = math.min(AmmoConfig.maxStock, (p.ammo[t] ?? 0) + AmmoConfig.packSize);
        p.equippedAmmo ??= t;
        return CrateReward(kind, '${AmmoConfig.packSize} ${d.name} ROUNDS', 'Load them in the shop AMMO tab', d.color);
      case CrateRewardKind.grenades:
        final before = p.grenades;
        p.grenades = math.min(p.grenadeCapacity, p.grenades + 3);
        final got = p.grenades - before;
        if (got == 0) {
          // Already full: coins instead.
          progression.addCoins(p, 300, p.stats);
          return const CrateReward(CrateRewardKind.coins, '300 COINS', 'Your grenade pouch was already full', Color(0xFFD4AE45));
        }
        return CrateReward(kind, '+$got GRENADES', 'Pouch topped up', const Color(0xFFC57B2E));
      case CrateRewardKind.cosmetic:
        final options = <(CosmeticSlot, CosmeticDef)>[
          for (final slot in CosmeticSlot.values)
            for (final d in CosmeticsConfig.items(slot))
              if (d.unlock.kind == UnlockKind.coins && !p.ownedIn(slot).contains(d.id)) (slot, d),
        ];
        if (options.isEmpty) {
          progression.addCoins(p, 1000, p.stats);
          return const CrateReward(CrateRewardKind.coins, '1000 COINS', 'You already own every item a crate can hold', Color(0xFFD4AE45),
              rare: true);
        }
        final (slot, d) = options[rnd.nextInt(options.length)];
        p.ownedIn(slot).add(d.id);
        return CrateReward(kind, d.name, 'New ${slot.name} for your locker', const Color(0xFF9BAA3C), rare: true);
      case CrateRewardKind.jackpot:
        progression.addCoins(p, 2000, p.stats);
        p.scrap += 60;
        return const CrateReward(CrateRewardKind.jackpot, 'JACKPOT', '2000 coins and 60 scrap', Color(0xFFE8D27A), rare: true);
    }
  }
}
