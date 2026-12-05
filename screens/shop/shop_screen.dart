import 'package:flutter/material.dart';

import '../../core/config/ammo_config.dart';
import '../../core/config/dog_config.dart';
import '../../core/config/economy_config.dart';
import '../../core/config/grenade_type_config.dart';
import '../../core/config/melee_config.dart';
import '../../core/config/weapon_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../models/melee_model.dart';
import '../../models/weapon_model.dart';
import '../../services/economy_service.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.services, this.initialTab = 0});
  final GameServices services;
  final int initialTab;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late int _tab = widget.initialTab;
  WeaponId _upgradeWeapon = WeaponId.pistol;

  GameServices get s => widget.services;

  static const _tabs = [
    ('WEAPONS', Icons.gps_fixed, Palette.accent),
    ('UPGRADES', Icons.upgrade, Palette.blood),
    ('MELEE', Icons.content_cut, Palette.steel),
    ('K9', Icons.pets, Palette.coin),
    ('GRENADES', Icons.brightness_7, Palette.amber),
    ('AMMO', Icons.local_fire_department, Color(0xFFE8862E)),
    ('SHIELD', Icons.shield, Palette.shield),
    ('GEAR', Icons.handyman, Palette.toxin),
  ];

  void _result(PurchaseResult r, String what) {
    final msg = switch (r) {
      PurchaseResult.ok => '$what purchased',
      PurchaseResult.notEnoughCoins => 'Not enough coins',
      PurchaseResult.notEnoughScrap => 'Not enough scrap',
      PurchaseResult.maxed => 'Already at max level',
      PurchaseResult.alreadyOwned => 'Already owned',
      PurchaseResult.notOwned => 'Buy it first',
      PurchaseResult.inventoryFull => 'Inventory full',
      PurchaseResult.locked => 'Reach wave ${MeleeConfig.unlockWave} to unlock melee weapons',
    };
    if (r == PurchaseResult.ok) {
      s.audio.purchase();
      final unlocked = s.achievements.evaluate(s.profile, sink: s.profile.stats);
      for (final a in unlocked) {
        _snack('ACHIEVEMENT: ${a.name}  (+${a.coins} coins)', Palette.amber);
        s.audio.achievement();
      }
      s.commit();
    } else {
      s.audio.click();
      _snack(msg, Palette.red);
    }
    setState(() {});
  }

  void _snack(String text, Color c) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w800, letterSpacing: 1)),
        backgroundColor: Palette.void2,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1400),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) => Column(
              children: [
                ScreenHeader(title: 'SHOP', trailing: CoinLabel(s.profile.coins, size: 18)),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (var i = 0; i < _tabs.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: NeonButton(
                            label: _tabs[i].$1,
                            icon: _tabs[i].$2,
                            dense: true,
                            color: _tab == i ? _tabs[i].$3 : Palette.textDim,
                            onTap: () {
                              s.audio.click();
                              setState(() => _tab = i);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: KeyedSubtree(key: ValueKey(_tab), child: _body()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_tab) {
        0 => _weapons(),
        1 => _upgrades(),
        2 => _melee(),
        3 => _dog(),
        4 => _grenades(),
        5 => _ammo(),
        6 => _shield(),
        _ => _gear(),
      };

  Widget _grid(List<Widget> cards) {
    return LayoutBuilder(builder: (context, box) {
      final cols = (box.maxWidth / 300).floor().clamp(1, 4);
      return GridView.count(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        crossAxisCount: cols,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: (box.maxWidth / cols) / 160,
        children: cards,
      );
    });
  }

  // ---------------------------------------------------------- weapons

  Widget _weapons() {
    final p = s.profile;
    final tier = WeaponId.values;
    return _grid([
      _ItemCard(
        color: Palette.accent,
        title: 'SECOND WEAPON SLOT',
        subtitle: 'PERMANENT UPGRADE',
        description: p.secondSlot
            ? 'Carry two firearms and swap between them during a run. Pick both in LOADOUT.'
            : 'Carry a second firearm and swap between them during a run. Without it you carry one gun.',
        price: p.secondSlot ? null : SlotConfig.secondSlotPrice,
        status: p.secondSlot ? 'OWNED' : null,
        coins: p.coins,
        actionLabel: p.secondSlot ? null : 'BUY',
        onAction: () => _result(s.economy.buySecondSlot(p), 'Second slot'),
      ),
      for (final d in WeaponConfig.defs.values)
        _ItemCard(
          color: d.color,
          title: d.name,
          subtitle: 'TIER ${tier.indexOf(d.id) + 1}  •  ${d.role.toUpperCase()}',
          description: d.description,
          info: 'DMG ${d.damage.toStringAsFixed(0)}${d.pellets > 1 ? 'x${d.pellets}' : ''} • MAG ${d.magazine} • '
              '${d.fireRate}/s • RNG ${d.range.toStringAsFixed(0)}',
          price: p.ownedWeapons.contains(d.id) ? null : d.price,
          status: p.ownedWeapons.contains(d.id)
              ? (p.equippedWeapon == d.id ? 'EQUIPPED' : (p.carriedWeapons.contains(d.id) ? 'SLOT 2' : 'OWNED'))
              : null,
          coins: p.coins,
          actionLabel: p.ownedWeapons.contains(d.id) ? (p.equippedWeapon == d.id ? null : 'EQUIP') : 'BUY',
          onAction: () {
            if (p.ownedWeapons.contains(d.id)) {
              s.economy.equipWeapon(p, d.id);
              s.audio.click();
              s.commit();
              setState(() {});
            } else {
              _result(s.economy.buyWeapon(p, d.id), d.name);
            }
          },
        ),
    ]);
  }

  // --------------------------------------------------------- upgrades

  Widget _upgrades() {
    final p = s.profile;
    final id = _upgradeWeapon;
    final d = WeaponConfig.defs[id]!;
    final owned = p.ownedWeapons.contains(id);
    return Column(
      children: [
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final w in WeaponId.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: NeonButton(
                    label: WeaponConfig.defs[w]!.name,
                    dense: true,
                    color: w == id ? WeaponConfig.defs[w]!.color : Palette.textDim,
                    onTap: () => setState(() => _upgradeWeapon = w),
                  ),
                ),
            ],
          ),
        ),
        if (!owned)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text('Buy the ${d.name} in WEAPONS to unlock its upgrades.',
                style: const TextStyle(color: Palette.amber, fontSize: 12)),
          ),
        Expanded(
          child: _grid([
            for (final stat in UpgradeStat.values)
              () {
                final lv = p.upgradeLevel(id, stat);
                final maxed = lv >= WeaponConfig.maxUpgradeLevel;
                return _ItemCard(
                  color: d.color,
                  title: d.statLabel(stat),
                  subtitle: d.name,
                  description: maxed
                      ? 'Fully upgraded: ${WeaponConfig.describe(id, stat, lv)}'
                      : '${WeaponConfig.describe(id, stat, lv)}  →  ${WeaponConfig.describe(id, stat, lv + 1)}',
                  level: lv,
                  maxLevel: WeaponConfig.maxUpgradeLevel,
                  price: maxed ? null : s.economy.weaponUpgradePrice(p, id, stat),
                  status: maxed ? 'MAX' : null,
                  coins: p.coins,
                  enabled: owned,
                  actionLabel: maxed ? null : 'UPGRADE',
                  onAction: () => _result(s.economy.upgradeWeapon(p, id, stat), stat.label),
                );
              }(),
          ]),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ melee

  Widget _melee() {
    final p = s.profile;
    final unlocked = s.economy.meleeUnlocked(p);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            unlocked
                ? 'Carried next to your gun. Strikes on its own when infected get close.'
                : 'LOCKED: reach wave ${MeleeConfig.unlockWave} in any Survival or Hardcore run (best: ${p.stats.highestWave}).',
            style: TextStyle(color: unlocked ? Palette.textDim : Palette.amber, fontSize: 12),
          ),
        ),
        Expanded(
          child: _grid([
            for (final d in MeleeConfig.defs.values)
              () {
                final owned = p.ownedMelee.contains(d.id);
                final equipped = p.equippedMelee == d.id;
                final lv = p.meleeLevel(d.id);
                final maxed = lv >= MeleeConfig.maxUpgradeLevel;
                final st = MeleeConfig.statsFor(d.id, lv);
                final tier = MeleeId.values.indexOf(d.id) + 1;
                return _ItemCard(
                  color: d.color,
                  title: d.name,
                  subtitle: 'TIER $tier  •  ${d.role.toUpperCase()}',
                  description: d.description,
                  info: d.continuous
                      ? '${(st.damage / d.tickSeconds).round()} DMG/s • REACH ${d.reach.round()}'
                      : 'DMG ${st.damage.round()} • EVERY ${st.cooldown.toStringAsFixed(2)}s • REACH ${d.reach.round()}',
                  level: owned ? lv : null,
                  maxLevel: owned ? MeleeConfig.maxUpgradeLevel : null,
                  price: owned ? (maxed ? null : s.economy.meleeUpgradePrice(p, d.id)) : d.price,
                  status: equipped ? 'EQUIPPED' : (owned ? 'OWNED' : (unlocked ? null : 'LOCKED')),
                  coins: p.coins,
                  enabled: unlocked || owned,
                  actionLabel: !owned ? 'BUY' : (!equipped ? 'EQUIP' : (maxed ? null : 'SHARPEN')),
                  onAction: () {
                    if (!owned) {
                      _result(s.economy.buyMelee(p, d.id), d.name);
                    } else if (!equipped) {
                      s.economy.equipMelee(p, d.id);
                      s.audio.click();
                      s.commit();
                      setState(() {});
                    } else {
                      _result(s.economy.upgradeMelee(p, d.id), 'Sharpen');
                    }
                  },
                );
              }(),
          ]),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- companion

  Widget _dog() {
    final p = s.profile;
    final st = DogConfig.statsFor(p.dogUpgrades);
    return _grid([
      _ItemCard(
        color: Palette.coin,
        title: 'K9 COMPANION',
        subtitle: 'LOYAL SHEPHERD',
        description: 'Fights at your side: hunts infected near you and fetches drops when things are calm. '
            'Gets back up a few seconds after going down.',
        info: 'BITE ${st.biteDamage.round()} • SPEED ${st.speed.round()} • HEALTH ${st.maxHealth.round()}',
        price: p.dogOwned ? null : DogConfig.price,
        status: p.dogOwned ? (p.dogEnabled ? 'WITH YOU' : 'AT HOME') : null,
        coins: p.coins,
        actionLabel: p.dogOwned ? (p.dogEnabled ? 'LEAVE HOME' : 'BRING ALONG') : 'BUY',
        onAction: () {
          if (!p.dogOwned) {
            _result(s.economy.buyDog(p), 'K9 companion');
          } else {
            p.dogEnabled = !p.dogEnabled;
            s.audio.click();
            s.commit();
            setState(() {});
          }
        },
      ),
      for (final stat in DogStat.values)
        () {
          final lv = p.dogUpgrades[stat] ?? 0;
          final maxed = lv >= DogConfig.maxLevel;
          String v(int l) {
            final x = DogConfig.statsFor({...p.dogUpgrades, stat: l});
            return switch (stat) {
              DogStat.bite => x.biteDamage.round().toString(),
              DogStat.speed => x.speed.round().toString(),
              DogStat.toughness => x.maxHealth.round().toString(),
            };
          }

          return _ItemCard(
            color: Palette.coin,
            title: stat.label,
            subtitle: 'K9 UPGRADE',
            description: maxed ? 'Fully upgraded: ${v(lv)}' : '${v(lv)}  →  ${v(lv + 1)}',
            level: lv,
            maxLevel: DogConfig.maxLevel,
            price: maxed || !p.dogOwned ? null : s.economy.dogUpgradePrice(p, stat),
            status: maxed ? 'MAX' : null,
            coins: p.coins,
            enabled: p.dogOwned,
            actionLabel: maxed ? null : 'UPGRADE',
            onAction: () => _result(s.economy.upgradeDog(p, stat), stat.label),
          );
        }(),
    ]);
  }

  // --------------------------------------------------------- grenades

  Widget _grenades() {
    final p = s.profile;
    final pack = s.economy.grenadePackCount(p);
    final cards = <Widget>[
      _ItemCard(
        color: Palette.amber,
        title: 'FRAG GRENADES',
        subtitle: 'CONSUMABLE',
        description: 'Area explosion. Bosses take ${(GrenadeConfig.bossDamageMultiplier * 100).round()}% damage. '
            'Carrying ${p.grenades}/${p.grenadeCapacity}.',
        info: pack > 0 ? 'Buy +$pack' : 'Inventory full',
        price: pack > 0 ? s.economy.grenadePackPrice(p) : null,
        status: pack > 0 ? null : 'FULL',
        coins: p.coins,
        actionLabel: pack > 0 ? 'BUY' : null,
        onAction: () => _result(s.economy.buyGrenades(p), 'Grenades'),
      ),
    ];
    for (final d in GrenadeTypeConfig.defs.values) {
      final owned = p.ownedGrenadeTypes.contains(d.type);
      final equipped = p.equippedGrenade == d.type;
      cards.add(_ItemCard(
        color: d.color,
        title: '${d.name} GRENADE',
        subtitle: 'GRENADE TYPE',
        description: d.description,
        price: owned ? null : d.price,
        status: equipped ? 'EQUIPPED' : (owned ? 'OWNED' : null),
        coins: p.coins,
        actionLabel: equipped ? null : (owned ? 'EQUIP' : 'BUY'),
        onAction: () {
          if (owned) {
            s.economy.equipGrenadeType(p, d.type);
            s.audio.click();
            s.commit();
            setState(() {});
          } else {
            _result(s.economy.buyGrenadeType(p, d.type), d.name);
          }
        },
      ));
    }
    for (final u in GrenadeUpgrade.values) {
      final lv = p.grenadeUpgrades[u] ?? 0;
      final maxed = lv >= GrenadeConfig.maxLevel;
      String v(int l) => switch (u) {
            GrenadeUpgrade.damage => GrenadeConfig.damage(l).toStringAsFixed(0),
            GrenadeUpgrade.radius => GrenadeConfig.radius(l).toStringAsFixed(0),
            GrenadeUpgrade.capacity => '${GrenadeConfig.capacity(l)}',
          };
      cards.add(_ItemCard(
        color: Palette.amber,
        title: switch (u) {
          GrenadeUpgrade.damage => 'BLAST DAMAGE',
          GrenadeUpgrade.radius => 'BLAST RADIUS',
          GrenadeUpgrade.capacity => 'CARRY CAPACITY',
        },
        subtitle: 'GRENADE UPGRADE',
        description: maxed ? 'Fully upgraded: ${v(lv)}' : '${v(lv)}  →  ${v(lv + 1)}',
        level: lv,
        maxLevel: GrenadeConfig.maxLevel,
        price: maxed ? null : s.economy.grenadeUpgradePrice(p, u),
        status: maxed ? 'MAX' : null,
        coins: p.coins,
        actionLabel: maxed ? null : 'UPGRADE',
        onAction: () => _result(s.economy.upgradeGrenade(p, u), 'Upgrade'),
      ));
    }
    return _grid(cards);
  }

  // ------------------------------------------------------------- ammo

  Widget _ammo() {
    final p = s.profile;
    final cards = <Widget>[
      _ItemCard(
        color: Palette.accent,
        title: 'STANDARD ROUNDS',
        subtitle: 'ALWAYS AVAILABLE',
        description: 'Plain bullets. Used when no special ammo is loaded or it runs out mid-run.',
        status: p.equippedAmmo == null ? 'LOADED' : null,
        coins: p.coins,
        actionLabel: p.equippedAmmo == null ? null : 'LOAD',
        onAction: () {
          s.economy.equipAmmo(p, null);
          s.audio.click();
          s.commit();
          setState(() {});
        },
      ),
    ];
    for (final d in AmmoConfig.defs) {
      final stock = p.ammo[d.type] ?? 0;
      final loaded = p.equippedAmmo == d.type;
      final pack = s.economy.ammoPackCount(p, d.type);
      cards.add(_ItemCard(
        color: d.color,
        title: '${d.name} AMMO',
        subtitle: loaded ? 'LOADED • $stock ROUNDS' : '$stock ROUNDS IN STOCK',
        description: d.description,
        info: pack > 0 ? 'Pack: +$pack rounds (1 per shot)' : 'Stock full (${AmmoConfig.maxStock})',
        price: pack > 0 ? (d.packPrice * pack / AmmoConfig.packSize).round() : null,
        status: loaded ? 'LOADED' : null,
        coins: p.coins,
        actionLabel: pack > 0 ? 'BUY' : (!loaded ? 'LOAD' : null),
        onAction: () {
          if (pack > 0) {
            _result(s.economy.buyAmmo(p, d.type), d.name);
          } else {
            s.economy.equipAmmo(p, d.type);
            s.commit();
            setState(() {});
          }
        },
      ));
      if (stock > 0 && !loaded && pack > 0) {
        cards.add(_ItemCard(
          color: d.color,
          title: 'LOAD ${d.name}',
          subtitle: '$stock ROUNDS READY',
          description: 'Take ${d.name.toLowerCase()} rounds into your next runs.',
          coins: p.coins,
          actionLabel: 'LOAD',
          onAction: () {
            s.economy.equipAmmo(p, d.type);
            s.audio.click();
            s.commit();
            setState(() {});
          },
        ));
      }
    }
    return _grid(cards);
  }

  // ----------------------------------------------------------- shield

  Widget _shield() {
    final p = s.profile;
    final lv = p.shieldLevel;
    final maxed = lv >= ShieldConfig.maxLevel;
    return _grid([
      _ItemCard(
        color: Palette.shield,
        title: 'ENERGY SHIELD',
        subtitle: 'DESTROYED ON DEATH',
        description: 'Absorbs ${ShieldConfig.capacity(lv).round()} damage before your health. '
            'Lasts until it breaks or you die; must be bought again after death.',
        price: p.shieldOwned ? null : ShieldConfig.price(lv),
        status: p.shieldOwned ? 'EQUIPPED' : null,
        coins: p.coins,
        actionLabel: p.shieldOwned ? null : 'BUY',
        onAction: () => _result(s.economy.buyShield(p), 'Shield'),
      ),
      _ItemCard(
        color: Palette.shield,
        title: 'SHIELD CAPACITY',
        subtitle: 'PERMANENT UPGRADE',
        description: maxed
            ? 'Fully upgraded: ${ShieldConfig.capacity(lv).round()}'
            : '${ShieldConfig.capacity(lv).round()}  →  ${ShieldConfig.capacity(lv + 1).round()} absorption',
        level: lv,
        maxLevel: ShieldConfig.maxLevel,
        price: maxed ? null : s.economy.shieldUpgradePrice(p),
        status: maxed ? 'MAX' : null,
        coins: p.coins,
        actionLabel: maxed ? null : 'UPGRADE',
        onAction: () => _result(s.economy.upgradeShield(p), 'Upgrade'),
      ),
    ]);
  }

  // ------------------------------------------------------------- gear

  Widget _gear() {
    final p = s.profile;
    return _grid([
      for (final g in GearId.values)
        () {
          final lv = p.gear[g] ?? 0;
          final maxed = lv >= GearConfig.maxLevel;
          return _ItemCard(
            color: Palette.toxin,
            title: GearConfig.names[g]!,
            subtitle: 'EQUIPMENT',
            description: GearConfig.descriptions[g]!,
            level: lv,
            maxLevel: GearConfig.maxLevel,
            price: maxed ? null : s.economy.gearPrice(p, g),
            status: maxed ? 'MAX' : null,
            coins: p.coins,
            actionLabel: maxed ? null : 'UPGRADE',
            onAction: () => _result(s.economy.upgradeGear(p, g), GearConfig.names[g]!),
          );
        }(),
    ]);
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.color,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.coins,
    this.info,
    this.price,
    this.status,
    this.level,
    this.maxLevel,
    this.actionLabel,
    this.onAction,
    this.enabled = true,
  });

  final Color color;
  final String title, subtitle, description;
  final String? info, status, actionLabel;
  final int? price, level, maxLevel;
  final int coins;
  final VoidCallback? onAction;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final affordable = price == null || coins >= price!;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: NeonPanel(
        color: color,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 14)),
                  Text(subtitle, style: AppTheme.label.copyWith(fontSize: 9)),
                ]),
              ),
              if (status != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(4)),
                  child: Text(status!, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                ),
            ]),
            const SizedBox(height: 6),
            Expanded(
              child: Text(description, style: const TextStyle(fontSize: 12, color: Palette.white), maxLines: 3, overflow: TextOverflow.ellipsis),
            ),
            if (info != null) Text(info!, style: const TextStyle(color: Palette.textDim, fontSize: 10)),
            if (level != null && maxLevel != null) ...[
              const SizedBox(height: 4),
              Row(children: [
                for (var i = 0; i < maxLevel!; i++)
                  Expanded(
                    child: Container(
                      height: 5,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: i < level! ? color : Palette.void2,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Text('LV $level/$maxLevel', style: const TextStyle(color: Palette.textDim, fontSize: 10, fontWeight: FontWeight.w700)),
              ]),
            ],
            const SizedBox(height: 6),
            Row(children: [
              if (price != null) CoinLabel(price!, size: 14) else const SizedBox.shrink(),
              const Spacer(),
              if (actionLabel != null)
                NeonButton(
                  label: actionLabel!,
                  dense: true,
                  color: affordable ? color : Palette.textDim,
                  enabled: enabled,
                  onTap: onAction,
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
