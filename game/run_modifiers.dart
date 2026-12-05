import 'dart:math' as math;

import '../core/config/base_config.dart';
import '../core/config/class_config.dart';
import '../core/config/perk_config.dart';
import '../core/config/skill_config.dart';
import '../core/config/pickup_config.dart';

/// Everything that changes the rules of one run on top of the permanent
/// loadout: perks picked between waves, timed power-ups and game-mode
/// mutators. Created per run, so it resets when the player dies.
class RunModifiers {
  final Map<PerkId, int> perks = {};

  // ---- Perk-derived values (recomputed by [_recompute]).
  double damageMul = 1;
  double fireRateMul = 1;
  double reloadMul = 1;
  double magazineMul = 1;
  int pierceBonus = 0;
  double critChance = 0;
  double perkSpeedMul = 1;
  double resistance = 0;
  double regen = 0;
  double lifeOnKill = 0;
  double perkCoinMul = 1;
  int grenadesPerWave = 0;
  double grenadeRadiusMul = 1;
  double pickupRadiusMul = 1;
  bool lastStand = false;

  // ---- Timed power-ups (seconds left).
  double doubleDamage = 0;
  double haste = 0;
  double infiniteAmmo = 0;

  // ---- Game-mode mutators (set once when the run starts).
  double enemyHealthMul = 1;
  double enemyDamageMul = 1;
  double enemySpeedMul = 1;
  double spawnCountMul = 1;
  double modeCoinMul = 1;
  double playerDamageMul = 1;
  bool pickupsEnabled = true;
  bool healingEnabled = true;
  double eliteChanceMul = 1;
  bool permanentDark = false;
  bool volatileDead = false;

  // ---- Class passives (set once when the run starts).
  double classDamageMul = 1;
  double classRegen = 0;
  double medkitMul = 1;
  double lightMul = 1;
  double blastTakenMul = 1;
  bool barrelImmune = false;
  int classGrenadesPerWave = 0;

  // ---- Skill tree (set once when the run starts).
  double skillDamageMul = 1;
  double skillReloadMul = 1;
  double skillCrit = 0;
  double skillFireRateMul = 1;
  double skillRegen = 0;
  double skillPickupMul = 1;
  double dropMul = 1;
  double skillMedkitMul = 1;
  double grenadeCooldownMul = 1;
  double waveGrenadeChance = 0;

  void applySkills(Map<SkillId, int> ranks) {
    double v(SkillId id) => SkillConfig.value(ranks, id);
    skillDamageMul = 1 + v(SkillId.steadyAim);
    skillReloadMul = 1 / (1 + v(SkillId.quickHands));
    skillCrit = v(SkillId.deadEye);
    skillFireRateMul = 1 + v(SkillId.hairTrigger);
    skillRegen = v(SkillId.secondWind);
    skillPickupMul = 1 + v(SkillId.magnetism);
    dropMul = 1 + v(SkillId.luckyFind);
    skillMedkitMul = 1 + v(SkillId.fieldMedic);
    grenadeCooldownMul = 1 - v(SkillId.fastFuse);
    waveGrenadeChance = v(SkillId.munitions);
    _recompute();
  }

  // ---- Camp bonuses (set once when the run starts).
  double baseDamageMul = 1;
  double basePickupMul = 1;
  double xpMul = 1;
  double baseCoinMul = 1;

  void applyBase(Map<BuildingId, int> levels) {
    baseDamageMul = 1 + BaseConfig.bonus(levels, BuildingId.armory);
    basePickupMul = 1 + BaseConfig.bonus(levels, BuildingId.quarters);
    xpMul = 1 + BaseConfig.bonus(levels, BuildingId.command);
    baseCoinMul = 1 + BaseConfig.bonus(levels, BuildingId.radio);
    _recompute();
  }

  void applyClass(ClassDef c) {
    classDamageMul = c.damageMul;
    classRegen = c.regen;
    medkitMul = c.medkitMul;
    lightMul = c.lightMul;
    blastTakenMul = c.blastTakenMul;
    barrelImmune = c.barrelImmune;
    classGrenadesPerWave = c.grenadesPerWave;
    _recompute();
  }

  int stacks(PerkId id) => perks[id] ?? 0;
  int get totalPerks => perks.values.fold(0, (a, b) => a + b);

  bool canTake(PerkId id) {
    final d = PerkConfig.of(id);
    if (!healingEnabled && (id == PerkId.patchUp || id == PerkId.fieldMedic || id == PerkId.vampire)) return false;
    if (!pickupsEnabled && id == PerkId.magnet) return false;
    return d.maxStacks == 0 || stacks(id) < d.maxStacks;
  }

  /// Picks up to [n] distinct perks the player can still take.
  List<PerkId> roll(math.Random rnd, {int n = PerkConfig.choices}) {
    final pool = [
      for (final d in PerkConfig.defs)
        if (canTake(d.id)) d.id,
    ]..shuffle(rnd);
    return pool.take(n).toList();
  }

  void add(PerkId id) {
    if (!PerkConfig.of(id).instant) perks[id] = stacks(id) + 1;
    _recompute();
  }

  void _recompute() {
    double s(PerkId id) => stacks(id).toDouble();
    damageMul = 1 + PerkConfig.damagePerStack * s(PerkId.hollowPoints);
    fireRateMul = (1 + PerkConfig.fireRatePerStack * s(PerkId.rapidFire)) * skillFireRateMul;
    reloadMul = math.pow(1 - PerkConfig.reloadPerStack, s(PerkId.quickHands)).toDouble() * skillReloadMul;
    magazineMul = 1 + PerkConfig.magazinePerStack * s(PerkId.extendedMags);
    pierceBonus = stacks(PerkId.piercing);
    critChance = PerkConfig.critPerStack * s(PerkId.critical) + skillCrit;
    perkSpeedMul = 1 + PerkConfig.speedPerStack * s(PerkId.sprinter);
    resistance = PerkConfig.resistancePerStack * s(PerkId.armorPlates);
    regen = PerkConfig.regenPerStack * s(PerkId.fieldMedic);
    lifeOnKill = PerkConfig.leechPerStack * s(PerkId.vampire);
    perkCoinMul = 1 + PerkConfig.coinsPerStack * s(PerkId.scavenger);
    grenadesPerWave = stacks(PerkId.demolition) + classGrenadesPerWave;
    grenadeRadiusMul = 1 + PerkConfig.grenadeRadiusPerStack * s(PerkId.demolition);
    pickupRadiusMul = (1 + PerkConfig.magnetPerStack * s(PerkId.magnet)) * basePickupMul * skillPickupMul;
    lastStand = stacks(PerkId.lastStand) > 0;
  }

  double get moveSpeedMul => perkSpeedMul * (haste > 0 ? PickupConfig.hasteSpeed : 1);
  double get coinMul => perkCoinMul * modeCoinMul * baseCoinMul;

  /// Final multiplier for one player hit. Returns `(multiplier, isCrit)`.
  (double, bool) rollDamage(math.Random rnd, double healthFraction) {
    var m = damageMul * playerDamageMul * classDamageMul * baseDamageMul * skillDamageMul;
    if (doubleDamage > 0) m *= 2;
    if (lastStand && healthFraction < PerkConfig.lastStandThreshold) m *= 1 + PerkConfig.lastStandBonus;
    final crit = critChance > 0 && rnd.nextDouble() < critChance;
    if (crit) m *= PerkConfig.critMultiplier;
    return (m, crit);
  }

  void tick(double dt) {
    if (doubleDamage > 0) doubleDamage = math.max(0, doubleDamage - dt);
    if (haste > 0) haste = math.max(0, haste - dt);
    if (infiniteAmmo > 0) infiniteAmmo = math.max(0, infiniteAmmo - dt);
  }
}
