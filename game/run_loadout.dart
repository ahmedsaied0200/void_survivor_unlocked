import 'components/player/survivor_painter.dart';
import '../core/config/ammo_config.dart';
import '../core/config/base_config.dart';
import '../core/config/skill_config.dart';
import '../core/config/class_config.dart';
import '../core/config/dog_config.dart';
import '../core/config/economy_config.dart';
import '../core/config/grenade_type_config.dart';
import '../core/config/melee_config.dart';
import '../models/melee_model.dart';
import '../services/meta_services.dart';
import '../services/progression_service.dart';
import '../core/config/game_config.dart';
import '../core/config/weapon_config.dart';
import '../models/player_profile.dart';
import '../models/weapon_model.dart';
import 'components/player/player.dart';

/// Immutable snapshot of everything a run needs from permanent progression.
/// Built once when a run starts; the game never reads the profile for stats.
class RunLoadout {
  const RunLoadout({
    required this.playerStats,
    required this.weapons,
    required this.equipped,
    required this.grenades,
    required this.grenadeDamage,
    required this.grenadeRadius,
    required this.shieldCapacity,
    this.gear,
    this.melee,
    this.dog,
    this.grenadeType = GrenadeType.frag,
    this.playerClass = ClassConfig.soldier,
    this.ammoType,
    this.ammoRounds = 0,
    this.baseLevels = const {},
    this.skills = const {},
  });

  /// Skill tree ranks.
  final Map<SkillId, int> skills;

  /// Camp building levels (permanent bonuses).
  final Map<BuildingId, int> baseLevels;

  /// Special ammo carried into the run (null = standard rounds).
  final AmmoType? ammoType;
  final int ammoRounds;

  final ClassDef playerClass;

  final GrenadeType grenadeType;

  /// Companion stats (null = no dog this run).
  final DogStats? dog;

  /// Melee weapon carried next to the guns (null = none).
  final MeleeStats? melee;

  /// Cosmetics (null = default look).
  final SurvivorGear? gear;

  final PlayerStats playerStats;
  final List<WeaponStats> weapons;
  final WeaponId equipped;
  final int grenades;
  final double grenadeDamage;
  final double grenadeRadius;

  /// 0 when no shield is owned.
  final double shieldCapacity;

  static const _cosmetics = CosmeticsService(ProgressionService());

  factory RunLoadout.fromProfile(PlayerProfile p) {
    final vitality = p.gear[GearId.vitality] ?? 0;
    final armor = p.gear[GearId.armor] ?? 0;
    final boots = p.gear[GearId.boots] ?? 0;
    final cls = ClassConfig.of(p.ownedClasses.contains(p.playerClass) ? p.playerClass : PlayerClass.soldier);
    WeaponStats ranged(WeaponStats s) => cls.rangeMul == 1
        ? s
        : WeaponStats(
            def: s.def,
            damage: s.damage,
            magazine: s.magazine,
            reloadTime: s.reloadTime,
            fireRate: s.fireRate,
            range: s.range * cls.rangeMul,
            explosiveRadius: s.explosiveRadius,
          );
    final weapons = p.carriedWeapons.map((id) => ranged(WeaponConfig.statsFor(id, p.upgradesFor(id)))).toList();
    final melee = p.equippedMelee;
    return RunLoadout(
      playerClass: cls,
      baseLevels: Map.unmodifiable(p.baseLevels),
      skills: Map.unmodifiable(p.skills),
      ammoType: p.equippedAmmo != null && (p.ammo[p.equippedAmmo] ?? 0) > 0 ? p.equippedAmmo : null,
      ammoRounds: p.equippedAmmo == null ? 0 : (p.ammo[p.equippedAmmo] ?? 0),
      playerStats: PlayerStats(
        maxHealth: (PlayerConfig.baseMaxHealth +
                GearConfig.maxHealthBonus(vitality) +
                LevelConfig.healthPerLevel * (p.level - 1)) *
            cls.healthMul *
            (1 + BaseConfig.bonus(p.baseLevels, BuildingId.barracks)) *
            (1 + SkillConfig.value(p.skills, SkillId.toughness)),
        speed: PlayerConfig.baseSpeed * GearConfig.speedMultiplier(boots) * cls.speedMul * (1 + SkillConfig.value(p.skills, SkillId.adrenaline)),
        damageResistance:
            PlayerConfig.baseDamageResistance + GearConfig.resistanceBonus(armor) + SkillConfig.value(p.skills, SkillId.thickSkin),
      ),
      weapons: weapons.isEmpty ? [ranged(WeaponConfig.statsFor(WeaponId.pistol, const {}))] : weapons,
      equipped: p.equippedWeapon,
      grenades: p.grenades,
      grenadeDamage: GrenadeConfig.damage(p.grenadeUpgrades[GrenadeUpgrade.damage] ?? 0) *
          cls.grenadeDamageMul *
          (1 + SkillConfig.value(p.skills, SkillId.bigBoom)),
      grenadeRadius: GrenadeConfig.radius(p.grenadeUpgrades[GrenadeUpgrade.radius] ?? 0) * (1 + SkillConfig.value(p.skills, SkillId.wideBlast)),
      shieldCapacity: p.shieldOwned ? ShieldConfig.capacity(p.shieldLevel) : 0,
      melee: melee == null ? null : MeleeConfig.statsFor(melee, p.meleeLevel(melee)),
      dog: p.dogOwned && p.dogEnabled
          ? DogConfig.statsFor(p.dogUpgrades,
              bonus: BaseConfig.bonus(p.baseLevels, BuildingId.kennel) + SkillConfig.value(p.skills, SkillId.packLeader))
          : null,
      grenadeType: p.ownedGrenadeTypes.contains(p.equippedGrenade) ? p.equippedGrenade : GrenadeType.frag,
      gear: SurvivorGear(
        skin: _cosmetics.activeSkin(p),
        finish: _cosmetics.activeFinish(p),
        headgear: _cosmetics.activeHeadgear(p),
        back: _cosmetics.activeBack(p),
        armband: cls.id == PlayerClass.soldier ? null : cls.color,
      ),
    );
  }
}
