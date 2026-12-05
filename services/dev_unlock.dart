import '../core/config/ammo_config.dart';
import '../core/config/base_config.dart';
import '../core/config/class_config.dart';
import '../core/config/cosmetics_config.dart';
import '../core/config/grenade_type_config.dart';
import '../core/config/side_config.dart';
import '../models/boss_model.dart';
import '../models/melee_model.dart';
import '../models/player_profile.dart';
import '../models/weapon_model.dart';

/// UNLOCKED EDITION: opens everything and starts with a fortune.
///
/// Runs on every launch. Unlocks are applied each time (idempotent); the
/// starting coins, scrap, keys and level are given once, the first time.
class DevUnlock {
  const DevUnlock._();

  static const int startCoins = 9999999999;
  static const int startScrap = 999999;

  static void apply(PlayerProfile p) {
    final firstTime = p.level < 100;
    if (firstTime) {
      p
        ..coins = startCoins
        ..scrap = startScrap
        ..keys = KeyConfig.maxKeys
        ..level = 100
        ..xp = 0
        ..grenades = p.grenadeCapacity;
    }
    // Every gun, melee weapon, class and grenade type.
    p.ownedWeapons.addAll(WeaponId.values);
    p.secondSlot = true;
    p.ownedMelee.addAll(MeleeId.values);
    p.equippedMelee ??= MeleeId.knife;
    p.ownedClasses.addAll(PlayerClass.values);
    p.ownedGrenadeTypes.addAll(GrenadeType.values);
    // Special ammo stocked.
    for (final t in AmmoType.values) {
      if ((p.ammo[t] ?? 0) == 0) p.ammo[t] = AmmoConfig.maxStock;
    }
    // K9 and shield.
    p.dogOwned = true;
    p.shieldOwned = true;
    // Every coin cosmetic owned; earned ones open through the stats below.
    for (final slot in CosmeticSlot.values) {
      for (final d in CosmeticsConfig.items(slot)) {
        if (d.unlock.kind == UnlockKind.coins) p.ownedIn(slot).add(d.id);
      }
    }
    // Maps, modes, melee shop, dungeon and wave-based items open by best
    // wave; boss trophies by one kill each.
    if (p.stats.highestWave < 100) p.stats.highestWave = 100;
    for (final b in BossType.values) {
      if (p.stats.bossKillsOf(b) == 0) p.stats.bossKills[b] = 1;
    }
    if (p.stats.totalBossesDefeated < BossType.values.length) p.stats.totalBossesDefeated = BossType.values.length;
    // Every story stage open (the one before counts as cleared).
    for (var id = 1; id < 30; id++) {
      p.storyStars.putIfAbsent(id, () => 1);
    }
    // Camp buildings start at level 1 so their bonuses show.
    for (final b in BuildingId.values) {
      p.baseLevels.putIfAbsent(b, () => 1);
    }
  }
}
