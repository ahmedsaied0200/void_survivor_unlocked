import '../core/config/map_config.dart';
import '../core/config/mode_config.dart';
import '../core/config/dungeon_config.dart';
import '../core/config/story_config.dart';
import '../models/player_profile.dart';
import '../services/meta_services.dart';
import '../services/progression_service.dart';
import 'void_survivor_game.dart';

/// What the player picked on the deploy screen: map, mode and (for the
/// weekly challenge) the active rule changes.
class RunSetup {
  const RunSetup({
    this.map = MapId.compound,
    this.mode = GameMode.survival,
    this.mutators = const [],
    this.weekKey = 0,
    this.stage,
    this.dungeonDay = 0,
  });

  /// Day number of the daily dungeon being played (0 = not a dungeon run).
  final int dungeonDay;
  bool get isDungeon => dungeonDay > 0;

  /// Today's daily dungeon.
  factory RunSetup.dungeon(DungeonDef d) => RunSetup(map: d.map, mutators: d.rules, stage: d.stage, dungeonDay: d.day);

  /// Story stage being played (null outside story mode).
  final StageDef? stage;
  bool get isStory => stage != null && !isDungeon;

  /// Runs with an objective (story stages and the dungeon).
  bool get hasObjective => stage != null;

  /// Story stage run on its own map.
  factory RunSetup.story(StageDef s) => RunSetup(map: s.map, stage: s);

  /// Escort rules: escort mode or an escort story stage.
  bool get hasEscort => mode == GameMode.escort || stage?.goal == StoryGoal.escort;

  final MapId map;
  final GameMode mode;
  final List<Mutator> mutators;
  final int weekKey;

  /// The player's saved choice, falling back to the defaults for anything
  /// that is still locked.
  factory RunSetup.fromProfile(PlayerProfile p) {
    const unlocks = CosmeticsService(ProgressionService());
    final mode = unlocks.modeUnlocked(p, p.selectedMode) ? p.selectedMode : GameMode.survival;
    final map = unlocks.mapUnlocked(p, p.selectedMap) ? p.selectedMap : MapId.compound;
    final weekly = mode == GameMode.weekly;
    return RunSetup(
      map: map,
      mode: mode,
      weekKey: weekly ? p.weeklyKey : 0,
      mutators: weekly ? ModeConfig.weeklyMutators(p.weeklyKey) : const [],
    );
  }

  bool get isBossRush => mode == GameMode.bossRush;

  /// Only classic rules count toward "highest wave" and its achievements.
  bool get countsForBestWave => stage == null && (mode == GameMode.survival || mode == GameMode.hardcore);

  /// Objective runs keep the shield when won; mode bests are not recorded.
  bool get recordsModeBest => stage == null;

  /// Day/night cycle: the classic modes only.
  bool get hasDayNight => stage == null && (mode == GameMode.survival || mode == GameMode.hardcore || mode == GameMode.weekly);

  /// Hardcore runs go in without the shield, so it is not used up.
  bool get usesShield => mode != GameMode.hardcore;

  /// Applies mode rules to a freshly loaded game.
  void applyTo(VoidSurvivorGame game) {
    final m = game.mods;
    final p = game.player;
    switch (mode) {
      case GameMode.survival:
        break;
      case GameMode.hardcore:
        m.healingEnabled = false;
        m.enemyDamageMul *= ModeConfig.hardcoreEnemyDamage;
        m.modeCoinMul *= ModeConfig.hardcoreCoins;
        p.shield = 0;
        p.shieldMax = 0;
      case GameMode.bossRush:
        m.modeCoinMul *= ModeConfig.bossRushCoins;
      case GameMode.weekly:
        m.modeCoinMul *= ModeConfig.weeklyCoins;
      case GameMode.escort:
        break;
    }
    for (final mu in mutators) {
      switch (mu) {
        case Mutator.horde:
          m.spawnCountMul *= ModeConfig.hordeSpawns;
        case Mutator.brutes:
          m.enemyHealthMul *= ModeConfig.brutesHealth;
        case Mutator.frenzy:
          m.enemySpeedMul *= ModeConfig.frenzySpeed;
        case Mutator.heavyHitters:
          m.enemyDamageMul *= ModeConfig.heavyHittersDamage;
        case Mutator.glassCannon:
          m.playerDamageMul *= ModeConfig.glassCannonDamage;
          p.stats.maxHealth *= ModeConfig.glassCannonHealth;
          p.health = p.stats.maxHealth;
        case Mutator.scarcity:
          m.pickupsEnabled = false;
        case Mutator.eliteSurge:
          m.eliteChanceMul *= ModeConfig.eliteSurgeChance;
        case Mutator.darkness:
          m.permanentDark = true;
        case Mutator.volatile:
          m.volatileDead = true;
        case Mutator.noHealing:
          m.healingEnabled = false;
      }
    }
  }
}
