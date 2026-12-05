import 'dart:math' as math;

import '../core/config/dog_config.dart';
import '../core/config/economy_config.dart';
import '../core/config/ammo_config.dart';
import '../core/config/base_config.dart';
import '../core/config/skill_config.dart';
import '../core/config/class_config.dart';
import '../core/config/grenade_type_config.dart';
import '../core/config/melee_config.dart';
import '../core/config/weapon_config.dart';
import '../models/melee_model.dart';
import '../models/player_profile.dart';
import '../models/weapon_model.dart';
import 'progression_service.dart';

enum PurchaseResult { ok, notEnoughCoins, notEnoughScrap, maxed, alreadyOwned, notOwned, inventoryFull, locked }

/// Shop rules. Validates every purchase before spending coins, so invalid
/// purchases (over max level, unowned weapon upgrades, full inventory) can't
/// happen even if the UI is wrong.
class EconomyService {
  const EconomyService(this.progression);

  final ProgressionService progression;

  // ---------------------------------------------------------------- weapons

  PurchaseResult buyWeapon(PlayerProfile p, WeaponId id) {
    if (p.ownedWeapons.contains(id)) return PurchaseResult.alreadyOwned;
    final price = WeaponConfig.defs[id]!.price;
    if (!progression.spend(p, price)) return PurchaseResult.notEnoughCoins;
    p.ownedWeapons.add(id);
    return PurchaseResult.ok;
  }

  /// Sets the main firearm. Picking the gun that is in the second slot
  /// swaps the two.
  bool equipWeapon(PlayerProfile p, WeaponId id) {
    if (!p.ownedWeapons.contains(id)) return false;
    if (p.secondaryWeapon == id) p.secondaryWeapon = p.equippedWeapon;
    p.equippedWeapon = id;
    return true;
  }

  // ------------------------------------------------------------ second slot

  PurchaseResult buySecondSlot(PlayerProfile p) {
    if (p.secondSlot) return PurchaseResult.alreadyOwned;
    if (!progression.spend(p, SlotConfig.secondSlotPrice)) return PurchaseResult.notEnoughCoins;
    p.secondSlot = true;
    p.secondaryWeapon ??= p.ownedWeapons.where((w) => w != p.equippedWeapon).lastOrNull;
    return PurchaseResult.ok;
  }

  /// Puts [id] in the second slot (null empties it).
  bool equipSecondary(PlayerProfile p, WeaponId? id) {
    if (!p.secondSlot) return false;
    if (id == null) {
      p.secondaryWeapon = null;
      return true;
    }
    if (!p.ownedWeapons.contains(id)) return false;
    if (id == p.equippedWeapon) {
      // Swap: the old secondary becomes the main gun.
      final old = p.secondaryWeapon;
      if (old == null) return false;
      p.equippedWeapon = old;
    }
    p.secondaryWeapon = id;
    return true;
  }

  // ------------------------------------------------------------ skills

  /// Whether a point can go into [id] right now.
  bool canLearn(PlayerProfile p, SkillId id) {
    final d = SkillConfig.of(id);
    return p.skillPointsLeft > 0 &&
        p.skillRank(id) < SkillConfig.maxRank &&
        p.branchPoints(d.branch) >= d.tier * SkillConfig.pointsPerTier;
  }

  bool learnSkill(PlayerProfile p, SkillId id) {
    if (!canLearn(p, id)) return false;
    p.skills[id] = p.skillRank(id) + 1;
    return true;
  }

  int respecPrice(PlayerProfile p) => SkillConfig.respecCost(p.skillPointsSpent);

  /// Takes every point back for coins.
  PurchaseResult respecSkills(PlayerProfile p) {
    if (p.skillPointsSpent == 0) return PurchaseResult.notOwned;
    if (!progression.spend(p, respecPrice(p))) return PurchaseResult.notEnoughCoins;
    p.skills.clear();
    return PurchaseResult.ok;
  }

  // ------------------------------------------------------------ base

  /// Scrap for the next level (0 when maxed).
  int buildingUpgradePrice(PlayerProfile p, BuildingId id) {
    final lv = p.buildingLevel(id);
    return lv >= BaseConfig.maxLevel ? 0 : BaseConfig.upgradeCosts[lv];
  }

  PurchaseResult upgradeBuilding(PlayerProfile p, BuildingId id) {
    final lv = p.buildingLevel(id);
    if (lv >= BaseConfig.maxLevel) return PurchaseResult.maxed;
    final cost = BaseConfig.upgradeCosts[lv];
    if (p.scrap < cost) return PurchaseResult.notEnoughScrap;
    p.scrap -= cost;
    p.baseLevels[id] = lv + 1;
    return PurchaseResult.ok;
  }

  // ------------------------------------------------------------ ammo

  /// Rounds a pack would add right now (0 when the stock is full).
  int ammoPackCount(PlayerProfile p, AmmoType t) =>
      math.max(0, math.min(AmmoConfig.packSize, AmmoConfig.maxStock - (p.ammo[t] ?? 0)));

  PurchaseResult buyAmmo(PlayerProfile p, AmmoType t) {
    final n = ammoPackCount(p, t);
    if (n <= 0) return PurchaseResult.inventoryFull;
    final price = (AmmoConfig.of(t).packPrice * n / AmmoConfig.packSize).round();
    if (!progression.spend(p, price)) return PurchaseResult.notEnoughCoins;
    p.ammo[t] = (p.ammo[t] ?? 0) + n;
    p.equippedAmmo ??= t;
    return PurchaseResult.ok;
  }

  /// Loads [t] for the next runs (null = standard rounds).
  void equipAmmo(PlayerProfile p, AmmoType? t) => p.equippedAmmo = t;

  // --------------------------------------------------------------- classes

  PurchaseResult buyClass(PlayerProfile p, PlayerClass c) {
    if (p.ownedClasses.contains(c)) return PurchaseResult.alreadyOwned;
    if (!progression.spend(p, ClassConfig.of(c).price)) return PurchaseResult.notEnoughCoins;
    p.ownedClasses.add(c);
    p.playerClass = c;
    return PurchaseResult.ok;
  }

  bool selectClass(PlayerProfile p, PlayerClass c) {
    if (!p.ownedClasses.contains(c)) return false;
    p.playerClass = c;
    return true;
  }

  // ---------------------------------------------------------- grenade types

  PurchaseResult buyGrenadeType(PlayerProfile p, GrenadeType t) {
    if (p.ownedGrenadeTypes.contains(t)) return PurchaseResult.alreadyOwned;
    if (!progression.spend(p, GrenadeTypeConfig.of(t).price)) return PurchaseResult.notEnoughCoins;
    p.ownedGrenadeTypes.add(t);
    p.equippedGrenade = t;
    return PurchaseResult.ok;
  }

  bool equipGrenadeType(PlayerProfile p, GrenadeType t) {
    if (!p.ownedGrenadeTypes.contains(t)) return false;
    p.equippedGrenade = t;
    return true;
  }

  // -------------------------------------------------------------- companion

  PurchaseResult buyDog(PlayerProfile p) {
    if (p.dogOwned) return PurchaseResult.alreadyOwned;
    if (!progression.spend(p, DogConfig.price)) return PurchaseResult.notEnoughCoins;
    p.dogOwned = true;
    p.dogEnabled = true;
    return PurchaseResult.ok;
  }

  int dogUpgradePrice(PlayerProfile p, DogStat s) {
    final lv = p.dogUpgrades[s] ?? 0;
    return lv >= DogConfig.maxLevel ? 0 : DogConfig.upgradeCosts[lv];
  }

  PurchaseResult upgradeDog(PlayerProfile p, DogStat s) {
    if (!p.dogOwned) return PurchaseResult.notOwned;
    final lv = p.dogUpgrades[s] ?? 0;
    if (lv >= DogConfig.maxLevel) return PurchaseResult.maxed;
    if (!progression.spend(p, DogConfig.upgradeCosts[lv])) return PurchaseResult.notEnoughCoins;
    p.dogUpgrades[s] = lv + 1;
    return PurchaseResult.ok;
  }

  // ------------------------------------------------------------------ melee

  bool meleeUnlocked(PlayerProfile p) => p.stats.highestWave >= MeleeConfig.unlockWave;

  PurchaseResult buyMelee(PlayerProfile p, MeleeId id) {
    if (p.ownedMelee.contains(id)) return PurchaseResult.alreadyOwned;
    if (!meleeUnlocked(p)) return PurchaseResult.locked;
    if (!progression.spend(p, MeleeConfig.of(id).price)) return PurchaseResult.notEnoughCoins;
    p.ownedMelee.add(id);
    p.equippedMelee ??= id;
    return PurchaseResult.ok;
  }

  /// Carries [id] next to the firearm (null = no melee weapon).
  bool equipMelee(PlayerProfile p, MeleeId? id) {
    if (id != null && !p.ownedMelee.contains(id)) return false;
    p.equippedMelee = id;
    return true;
  }

  int meleeUpgradePrice(PlayerProfile p, MeleeId id) => MeleeConfig.upgradeCost(id, p.meleeLevel(id));

  PurchaseResult upgradeMelee(PlayerProfile p, MeleeId id) {
    if (!p.ownedMelee.contains(id)) return PurchaseResult.notOwned;
    final lv = p.meleeLevel(id);
    if (lv >= MeleeConfig.maxUpgradeLevel) return PurchaseResult.maxed;
    if (!progression.spend(p, MeleeConfig.upgradeCost(id, lv))) return PurchaseResult.notEnoughCoins;
    p.meleeUpgrades[id] = lv + 1;
    return PurchaseResult.ok;
  }

  int weaponUpgradePrice(PlayerProfile p, WeaponId id, UpgradeStat s) =>
      WeaponConfig.upgradeCost(id, s, p.upgradeLevel(id, s));

  PurchaseResult upgradeWeapon(PlayerProfile p, WeaponId id, UpgradeStat s) {
    if (!p.ownedWeapons.contains(id)) return PurchaseResult.notOwned;
    final lv = p.upgradeLevel(id, s);
    if (lv >= WeaponConfig.maxUpgradeLevel) return PurchaseResult.maxed;
    if (!progression.spend(p, WeaponConfig.upgradeCost(id, s, lv))) return PurchaseResult.notEnoughCoins;
    p.upgradesFor(id)[s] = lv + 1;
    return PurchaseResult.ok;
  }

  // --------------------------------------------------------------- grenades

  /// Buys up to one pack, limited by remaining capacity. Price is per
  /// grenade actually added.
  int grenadePackCount(PlayerProfile p) =>
      math.max(0, math.min(GrenadeConfig.packSize, p.grenadeCapacity - p.grenades));

  int grenadePackPrice(PlayerProfile p) => grenadePackCount(p) * GrenadeConfig.pricePerGrenade;

  PurchaseResult buyGrenades(PlayerProfile p) {
    final n = grenadePackCount(p);
    if (n <= 0) return PurchaseResult.inventoryFull;
    if (!progression.spend(p, n * GrenadeConfig.pricePerGrenade)) return PurchaseResult.notEnoughCoins;
    p.grenades += n;
    return PurchaseResult.ok;
  }

  int grenadeUpgradePrice(PlayerProfile p, GrenadeUpgrade u) {
    final lv = p.grenadeUpgrades[u] ?? 0;
    return lv >= GrenadeConfig.maxLevel ? 0 : GrenadeConfig.upgradeCosts[lv];
  }

  PurchaseResult upgradeGrenade(PlayerProfile p, GrenadeUpgrade u) {
    final lv = p.grenadeUpgrades[u] ?? 0;
    if (lv >= GrenadeConfig.maxLevel) return PurchaseResult.maxed;
    if (!progression.spend(p, GrenadeConfig.upgradeCosts[lv])) return PurchaseResult.notEnoughCoins;
    p.grenadeUpgrades[u] = lv + 1;
    return PurchaseResult.ok;
  }

  // ----------------------------------------------------------------- shield

  PurchaseResult buyShield(PlayerProfile p) {
    if (p.shieldOwned) return PurchaseResult.alreadyOwned;
    if (!progression.spend(p, ShieldConfig.price(p.shieldLevel))) return PurchaseResult.notEnoughCoins;
    p.shieldOwned = true;
    return PurchaseResult.ok;
  }

  int shieldUpgradePrice(PlayerProfile p) =>
      p.shieldLevel >= ShieldConfig.maxLevel ? 0 : ShieldConfig.upgradeCosts[p.shieldLevel];

  PurchaseResult upgradeShield(PlayerProfile p) {
    if (p.shieldLevel >= ShieldConfig.maxLevel) return PurchaseResult.maxed;
    if (!progression.spend(p, ShieldConfig.upgradeCosts[p.shieldLevel])) return PurchaseResult.notEnoughCoins;
    p.shieldLevel++;
    return PurchaseResult.ok;
  }

  // ------------------------------------------------------------------- gear

  int gearPrice(PlayerProfile p, GearId g) {
    final lv = p.gear[g] ?? 0;
    return lv >= GearConfig.maxLevel ? 0 : GearConfig.costs[g]![lv];
  }

  PurchaseResult upgradeGear(PlayerProfile p, GearId g) {
    final lv = p.gear[g] ?? 0;
    if (lv >= GearConfig.maxLevel) return PurchaseResult.maxed;
    if (!progression.spend(p, GearConfig.costs[g]![lv])) return PurchaseResult.notEnoughCoins;
    p.gear[g] = lv + 1;
    return PurchaseResult.ok;
  }
}
