import '../core/config/cosmetics_config.dart';
import '../core/config/map_config.dart';
import '../core/config/mode_config.dart';
import '../models/player_profile.dart';
import 'economy_service.dart';
import 'progression_service.dart';

/// Outfits, headgear, back items, weapon finishes, maps and modes: what is
/// unlocked and equipped.
class CosmeticsService {
  const CosmeticsService(this.progression);
  final ProgressionService progression;

  bool meets(PlayerProfile p, Unlock u) => switch (u.kind) {
        UnlockKind.free => true,
        UnlockKind.coins => false, // must be bought
        UnlockKind.bestWave => p.stats.highestWave >= u.value,
        UnlockKind.bossKills => p.stats.totalBossesDefeated >= u.value,
        UnlockKind.achievements => p.achievements.values.where((a) => a.unlocked).length >= u.value,
        UnlockKind.playerLevel => p.level >= u.value,
        UnlockKind.bossTrophy => p.stats.bossKillsOf(u.boss!) >= 1,
      };

  bool owns(PlayerProfile p, CosmeticSlot slot, CosmeticDef d) => p.ownedIn(slot).contains(d.id) || meets(p, d.unlock);

  PurchaseResult buy(PlayerProfile p, CosmeticSlot slot, CosmeticDef d) {
    if (owns(p, slot, d)) return PurchaseResult.alreadyOwned;
    if (d.unlock.kind != UnlockKind.coins) return PurchaseResult.notOwned;
    if (!progression.spend(p, d.unlock.value)) return PurchaseResult.notEnoughCoins;
    p.ownedIn(slot).add(d.id);
    return PurchaseResult.ok;
  }

  bool equip(PlayerProfile p, CosmeticSlot slot, CosmeticDef d) {
    if (!owns(p, slot, d)) return false;
    p.setEquipped(slot, d.id);
    return true;
  }

  /// What to draw for a slot: falls back to the default if the saved item
  /// is no longer available (edited save).
  CosmeticDef active(PlayerProfile p, CosmeticSlot slot) {
    final d = CosmeticsConfig.find(slot, p.equippedIn(slot));
    return owns(p, slot, d) ? d : CosmeticsConfig.find(slot, CosmeticsConfig.defaultId(slot));
  }

  // Typed shortcuts.
  bool ownsSkin(PlayerProfile p, SkinDef s) => owns(p, CosmeticSlot.outfit, s);
  bool ownsFinish(PlayerProfile p, FinishDef f) => owns(p, CosmeticSlot.finish, f);
  PurchaseResult buySkin(PlayerProfile p, SkinDef s) => buy(p, CosmeticSlot.outfit, s);
  PurchaseResult buyFinish(PlayerProfile p, FinishDef f) => buy(p, CosmeticSlot.finish, f);
  bool equipSkin(PlayerProfile p, SkinDef s) => equip(p, CosmeticSlot.outfit, s);
  bool equipFinish(PlayerProfile p, FinishDef f) => equip(p, CosmeticSlot.finish, f);
  SkinDef activeSkin(PlayerProfile p) => active(p, CosmeticSlot.outfit) as SkinDef;
  FinishDef activeFinish(PlayerProfile p) => active(p, CosmeticSlot.finish) as FinishDef;
  HeadgearDef activeHeadgear(PlayerProfile p) => active(p, CosmeticSlot.headgear) as HeadgearDef;
  BackDef activeBack(PlayerProfile p) => active(p, CosmeticSlot.back) as BackDef;

  bool mapUnlocked(PlayerProfile p, MapId id) => p.stats.highestWave >= MapConfig.of(id).unlockWave;
  bool modeUnlocked(PlayerProfile p, GameMode m) => p.stats.highestWave >= ModeConfig.of(m).unlockWave;
}
