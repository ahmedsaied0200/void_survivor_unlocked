import 'package:flutter/material.dart';

import '../../core/config/class_config.dart';
import '../../core/config/economy_config.dart';
import '../../core/config/melee_config.dart';
import '../../core/config/weapon_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/run_loadout.dart';
import '../../models/melee_model.dart';
import '../../models/weapon_model.dart';
import '../../services/economy_service.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';
import '../shop/shop_screen.dart';
import '../skills/skills_screen.dart';

/// Shows what the next run will use and lets the player pick the starting
/// weapon. (All owned weapons can be cycled in-game.)
class LoadoutScreen extends StatelessWidget {
  const LoadoutScreen({super.key, required this.services});
  final GameServices services;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: services,
            builder: (context, _) {
              final p = services.profile;
              final lo = RunLoadout.fromProfile(p);
              return Column(
                children: [
                  ScreenHeader(
                    title: 'LOADOUT',
                    trailing: NeonButton(
                      label: 'SHOP',
                      dense: true,
                      icon: Icons.storefront,
                      color: Palette.coin,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShopScreen(services: services))),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Skill tree entry, highlighted while points are waiting.
                          GestureDetector(
                            key: const ValueKey('loadout-skills'),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SkillsScreen(services: services))),
                            child: NeonPanel(
                              color: p.skillPointsLeft > 0 ? Palette.toxin : Palette.accent,
                              glow: p.skillPointsLeft > 0,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Row(children: [
                                Icon(Icons.account_tree, size: 16, color: p.skillPointsLeft > 0 ? Palette.toxin : Palette.accent),
                                const SizedBox(width: 8),
                                const Expanded(child: Text('SKILL TREE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 12))),
                                Text(p.skillPointsLeft > 0 ? '${p.skillPointsLeft} POINTS TO SPEND' : '${p.skillPointsSpent} POINTS SPENT',
                                    style: TextStyle(color: p.skillPointsLeft > 0 ? Palette.toxin : Palette.textDim, fontSize: 10, fontWeight: FontWeight.w800)),
                                const Icon(Icons.chevron_right, size: 16, color: Palette.textDim),
                              ]),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text('CLASS', style: AppTheme.label),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final c in ClassConfig.defs) _classCard(context, c),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text('MAIN WEAPON', style: AppTheme.label),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final id in WeaponId.values) _weaponCard(context, id, second: false),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text('SECOND WEAPON', style: AppTheme.label),
                          const SizedBox(height: 8),
                          if (!p.secondSlot)
                            Text('Buy the SECOND WEAPON SLOT in the shop to carry two guns (${SlotConfig.secondSlotPrice} coins).',
                                style: const TextStyle(color: Palette.amber, fontSize: 12))
                          else
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                for (final id in WeaponId.values)
                                  if (p.ownedWeapons.contains(id) && id != p.equippedWeapon) _weaponCard(context, id, second: true),
                                if (p.ownedWeapons.length < 2)
                                  const Text('Buy another gun to fill this slot.', style: TextStyle(color: Palette.textDim, fontSize: 12)),
                              ],
                            ),
                          const SizedBox(height: 16),
                          const Text('MELEE (STRIKES AUTOMATICALLY)', style: AppTheme.label),
                          const SizedBox(height: 8),
                          if (p.ownedMelee.isEmpty)
                            Text(
                                services.economy.meleeUnlocked(p)
                                    ? 'Buy a melee weapon in the shop (MELEE tab).'
                                    : 'Melee weapons unlock in the shop at wave ${MeleeConfig.unlockWave}.',
                                style: const TextStyle(color: Palette.amber, fontSize: 12))
                          else
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                for (final id in MeleeId.values)
                                  if (p.ownedMelee.contains(id)) _meleeCard(id),
                                _meleeCard(null),
                              ],
                            ),
                          const SizedBox(height: 16),
                          const Text('SURVIVOR', style: AppTheme.label),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _statBox('MAX HEALTH', lo.playerStats.maxHealth.round().toString(), Palette.health),
                              _statBox('SPEED', lo.playerStats.speed.round().toString(), Palette.accent),
                              _statBox('RESISTANCE', '${(lo.playerStats.damageResistance * 100).round()}%', Palette.steel),
                              _statBox('SHIELD', p.shieldOwned ? '${lo.shieldCapacity.round()}' : 'NONE',
                                  p.shieldOwned ? Palette.shield : Palette.textDim),
                              _statBox('GRENADES', '${p.grenades}/${p.grenadeCapacity}', Palette.amber),
                              _statBox('BLAST', '${lo.grenadeDamage.round()} DMG / ${lo.grenadeRadius.round()}R', Palette.amber),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text('CONTROLS', style: AppTheme.label),
                          const SizedBox(height: 6),
                          const Text(
                            'Left thumb: move  •  FIRE: hold to shoot (auto-aim)  •  Grenade  •  Reload  •  Swap weapon\n'
                            'Keyboard: WASD move • Space fire • G grenade • R reload • Q swap • Esc pause',
                            style: TextStyle(color: Palette.textDim, fontSize: 11, height: 1.5),
                          ),
                          const SizedBox(height: 4),
                          Text('Gear: Vitality ${p.gear[GearId.vitality] ?? 0}/5 • Armor ${p.gear[GearId.armor] ?? 0}/5 • Boots ${p.gear[GearId.boots] ?? 0}/5',
                              style: const TextStyle(color: Palette.textDim, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _classCard(BuildContext context, ClassDef c) {
    final p = services.profile;
    final owned = p.ownedClasses.contains(c.id);
    final selected = p.playerClass == c.id;
    return GestureDetector(
      onTap: () {
        if (owned) {
          services.economy.selectClass(p, c.id);
          services.audio.click();
          services.commit();
          return;
        }
        final r = services.economy.buyClass(p, c.id);
        if (r == PurchaseResult.ok) {
          services.audio.purchase();
          services.commit();
        } else {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text('Need ${c.price} coins to unlock the ${c.name}.')));
        }
      },
      child: SizedBox(
        width: 210,
        child: NeonPanel(
          color: selected ? c.color : Palette.textDim,
          glow: selected,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(width: 10, height: 10, color: c.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(c.name, style: TextStyle(color: c.color, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 12)),
                ),
                if (selected) const Icon(Icons.check_circle, color: Palette.toxin, size: 15),
                if (!owned) const Icon(Icons.lock, color: Palette.textDim, size: 15),
              ]),
              const SizedBox(height: 2),
              Text(c.tagline, style: const TextStyle(color: Palette.textDim, fontSize: 10, fontStyle: FontStyle.italic)),
              const SizedBox(height: 4),
              for (final t in c.traits)
                Text(t,
                    style: TextStyle(
                        color: t.startsWith('-') ? Palette.red : Palette.white, fontSize: 10, height: 1.35)),
              const SizedBox(height: 4),
              Text(
                  selected
                      ? 'SELECTED'
                      : owned
                          ? 'TAP TO SELECT'
                          : 'UNLOCK • ${c.price} COINS',
                  style: AppTheme.label.copyWith(fontSize: 9, color: selected ? Palette.toxin : (owned ? Palette.textDim : Palette.coin))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meleeCard(MeleeId? id) {
    final p = services.profile;
    final equipped = p.equippedMelee == id;
    final d = id == null ? null : MeleeConfig.of(id);
    final st = id == null ? null : MeleeConfig.statsFor(id, p.meleeLevel(id));
    return GestureDetector(
      onTap: () {
        services.economy.equipMelee(p, id);
        services.audio.click();
        services.commit();
      },
      child: SizedBox(
        width: 160,
        child: NeonPanel(
          color: equipped ? (d?.color ?? Palette.accent) : Palette.textDim,
          glow: equipped,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(d?.name ?? 'NONE',
                      style: TextStyle(color: d?.color ?? Palette.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 12)),
                ),
                if (equipped) const Icon(Icons.check_circle, color: Palette.toxin, size: 15),
              ]),
              const SizedBox(height: 4),
              if (d != null && st != null)
                _line(d.continuous ? 'DMG/s' : 'DAMAGE', d.continuous ? (st.damage / d.tickSeconds).toStringAsFixed(0) : st.damage.toStringAsFixed(0)),
              if (d != null && st != null && !d.continuous) _line('EVERY', '${st.cooldown.toStringAsFixed(2)}s'),
              Text(equipped ? 'EQUIPPED' : 'TAP TO EQUIP', style: AppTheme.label.copyWith(fontSize: 9, color: equipped ? Palette.toxin : Palette.textDim)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _weaponCard(BuildContext context, WeaponId id, {required bool second}) {
    final p = services.profile;
    final d = WeaponConfig.defs[id]!;
    final owned = p.ownedWeapons.contains(id);
    final equipped = second ? p.secondaryWeapon == id : p.equippedWeapon == id;
    final st = WeaponConfig.statsFor(id, p.upgradesFor(id));
    return GestureDetector(
      onTap: owned
          ? () {
              if (second) {
                services.economy.equipSecondary(p, equipped ? null : id);
              } else {
                services.economy.equipWeapon(p, id);
              }
              services.audio.click();
              services.commit();
            }
          : null,
      child: SizedBox(
        width: 200,
        child: Opacity(
          opacity: owned ? 1 : 0.45,
          child: NeonPanel(
            color: equipped ? d.color : Palette.textDim,
            glow: equipped,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text(d.name, style: TextStyle(color: d.color, fontWeight: FontWeight.w900, letterSpacing: 2))),
                  if (equipped) const Icon(Icons.check_circle, color: Palette.toxin, size: 16),
                  if (!owned) const Icon(Icons.lock, color: Palette.textDim, size: 16),
                ]),
                const SizedBox(height: 6),
                _line('DPS', st.dps.toStringAsFixed(0)),
                _line(d.statLabel(UpgradeStat.magazine), '${st.magazine}'),
                _line('RELOAD', '${st.reloadTime.toStringAsFixed(2)}s'),
                _line('RANGE', st.range.toStringAsFixed(0)),
                const SizedBox(height: 4),
                Text(owned ? (equipped ? (second ? 'EQUIPPED • TAP TO EMPTY' : 'EQUIPPED') : 'TAP TO EQUIP') : 'LOCKED • ${d.price} COINS',
                    style: AppTheme.label.copyWith(fontSize: 9, color: equipped ? Palette.toxin : Palette.textDim)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Row(children: [
          Text(k, style: const TextStyle(color: Palette.textDim, fontSize: 10, letterSpacing: 1)),
          const Spacer(),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        ]),
      );

  Widget _statBox(String label, String value, Color c) => SizedBox(
        width: 150,
        child: NeonPanel(
          color: c,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 15)),
              Text(label, style: AppTheme.label.copyWith(fontSize: 9)),
            ],
          ),
        ),
      );
}
