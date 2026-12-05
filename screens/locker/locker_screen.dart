import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/config/cosmetics_config.dart';
import '../../core/config/weapon_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/components/player/survivor_painter.dart';
import '../../models/melee_model.dart';
import '../../models/weapon_model.dart';
import '../../services/economy_service.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';

/// Outfits, headgear, back items and weapon finishes.
class LockerScreen extends StatefulWidget {
  const LockerScreen({super.key, required this.services});
  final GameServices services;

  @override
  State<LockerScreen> createState() => _LockerScreenState();
}

class _LockerScreenState extends State<LockerScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  CosmeticSlot _slot = CosmeticSlot.outfit;

  /// Items being tried on in the preview (may not be owned yet).
  final Map<CosmeticSlot, String> _preview = {};

  GameServices get s => widget.services;

  static const _tabs = [
    (CosmeticSlot.outfit, 'OUTFITS', Icons.person),
    (CosmeticSlot.headgear, 'HEADGEAR', Icons.face),
    (CosmeticSlot.back, 'BACK', Icons.backpack),
    (CosmeticSlot.finish, 'WEAPON FINISH', Icons.brush),
  ];

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _toast(String text, Color color) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
        backgroundColor: Palette.void1,
        duration: const Duration(milliseconds: 1400),
      ));
  }

  CosmeticDef _shown(CosmeticSlot slot) =>
      CosmeticsConfig.find(slot, _preview[slot] ?? s.cosmetics.active(s.profile, slot).id);

  SurvivorGear get _gear => SurvivorGear(
        skin: _shown(CosmeticSlot.outfit) as SkinDef,
        finish: _shown(CosmeticSlot.finish) as FinishDef,
        headgear: _shown(CosmeticSlot.headgear) as HeadgearDef,
        back: _shown(CosmeticSlot.back) as BackDef,
      );

  void _act(CosmeticDef d) {
    final p = s.profile;
    if (s.cosmetics.owns(p, _slot, d)) {
      s.cosmetics.equip(p, _slot, d);
      s.audio.click();
      s.commit();
      setState(() => _preview.remove(_slot));
      return;
    }
    switch (s.cosmetics.buy(p, _slot, d)) {
      case PurchaseResult.ok:
        s.audio.purchase();
        s.haptics.medium();
        _toast('${d.name} UNLOCKED', Palette.toxin);
      case PurchaseResult.notEnoughCoins:
        _toast('NOT ENOUGH COINS', Palette.red);
      default:
        break;
    }
    s.commit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final p = s.profile;
              return Column(
                children: [
                  ScreenHeader(title: 'LOCKER', trailing: CoinLabel(p.coins, size: 16)),
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) {
                      final wide = box.maxWidth >= 620;
                      final preview = _previewPanel(wide ? math.min(box.maxHeight - 60, 230.0) : 150);
                      final list = _list();
                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                                width: math.min(260, box.maxWidth * 0.32),
                                child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: preview)),
                            Expanded(child: list),
                          ],
                        );
                      }
                      return Column(children: [
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: preview),
                        Expanded(child: list),
                      ]);
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _previewPanel(double size) {
    final weapon = WeaponConfig.defs[s.profile.equippedWeapon]!;
    final gear = _gear;
    return NeonPanel(
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: size,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _spin,
              builder: (context, _) => CustomPaint(
                painter: _SurvivorPreview(gear, weapon.style, weapon.gunLength, weapon.gunWidth, weapon.color, _spin.value, s.profile.equippedMelee),
              ),
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('${gear.skin.name}  •  ${gear.headgear.name}',
                maxLines: 1, style: const TextStyle(color: Palette.white, fontWeight: FontWeight.w900, letterSpacing: 2)),
          ),
          Text('${gear.back.name}  •  ${gear.finish.name} FINISH', style: AppTheme.label.copyWith(fontSize: 9)),
        ],
      ),
    );
  }

  Widget _list() {
    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
            children: [
              for (final t in _tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: NeonButton(
                    label: t.$2,
                    dense: true,
                    icon: t.$3,
                    color: _slot == t.$1 ? Palette.accent : Palette.textDim,
                    onTap: () => setState(() => _slot = t.$1),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= 560 ? 3 : (box.maxWidth >= 340 ? 2 : 1);
            const gap = 8.0;
            final w = (box.maxWidth - 24 - gap * (cols - 1)) / cols;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
              child: Wrap(spacing: gap, runSpacing: gap, children: [
                for (final d in CosmeticsConfig.items(_slot)) _card(d, w),
              ]),
            );
          }),
        ),
      ],
    );
  }

  List<Color> _swatches(CosmeticDef d) => switch (d) {
        SkinDef s => [s.uniform, s.vest, s.helmetLight, if (s.trim != null) s.trim!],
        FinishDef f => [f.metal, f.dark],
        HeadgearDef h => [h.style == HeadgearStyle.helmet ? const Color(0xFF3E4430) : h.color],
        BackDef b => [b.color],
        _ => const [],
      };

  Widget _card(CosmeticDef d, double width) {
    final p = s.profile;
    return _CosmeticCard(
      width: width,
      name: d.name,
      description: d.description,
      swatches: _swatches(d),
      unlock: d.unlock,
      owned: s.cosmetics.owns(p, _slot, d),
      equipped: s.cosmetics.active(p, _slot).id == d.id,
      previewing: _preview[_slot] == d.id,
      coins: p.coins,
      onPreview: () => setState(() => _preview[_slot] = d.id),
      onAction: () => _act(d),
    );
  }
}

class _CosmeticCard extends StatelessWidget {
  const _CosmeticCard({
    required this.width,
    required this.name,
    required this.description,
    required this.swatches,
    required this.unlock,
    required this.owned,
    required this.equipped,
    required this.previewing,
    required this.coins,
    required this.onPreview,
    required this.onAction,
  });

  final double width;
  final String name;
  final String description;
  final List<Color> swatches;
  final Unlock unlock;
  final bool owned;
  final bool equipped;
  final bool previewing;
  final int coins;
  final VoidCallback onPreview;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final buyable = unlock.kind == UnlockKind.coins;
    final color = equipped ? Palette.toxin : (previewing ? Palette.accent : Palette.textDim);
    return GestureDetector(
      onTap: onPreview,
      child: SizedBox(
        width: width,
        child: NeonPanel(
          color: color,
          glow: equipped || previewing,
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                for (final c in swatches)
                  Container(
                    width: 16,
                    height: 16,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(color: c, border: Border.all(color: const Color(0x55FFFFFF), width: 0.5)),
                  ),
                const Spacer(),
                if (equipped) const Icon(Icons.check_circle, color: Palette.toxin, size: 16),
                if (!owned) const Icon(Icons.lock, color: Palette.textDim, size: 15),
              ]),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(name, style: const TextStyle(color: Palette.white, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 13)),
              ),
              const SizedBox(height: 2),
              Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Palette.textDim, fontSize: 11, height: 1.25)),
              const SizedBox(height: 8),
              if (equipped)
                Text('EQUIPPED', style: AppTheme.label.copyWith(color: Palette.toxin, fontSize: 10))
              else if (owned)
                NeonButton(label: 'EQUIP', dense: true, onTap: onAction)
              else if (buyable)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  NeonButton(label: 'BUY', dense: true, color: Palette.coin, enabled: coins >= unlock.value, onTap: onAction),
                  const SizedBox(width: 8),
                  CoinLabel(unlock.value, size: 12),
                ])
              else
                Text(unlock.label, style: AppTheme.label.copyWith(color: Palette.amber, fontSize: 9.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurvivorPreview extends CustomPainter {
  _SurvivorPreview(this.gear, this.style, this.gunLength, this.gunWidth, this.accent, this.t, this.melee);
  final SurvivorGear gear;
  final GunStyle style;
  final double gunLength, gunWidth;
  final Color accent;
  final double t;
  final MeleeId? melee;

  static final SurvivorFrame _frame = SurvivorFrame();

  @override
  void paint(Canvas canvas, Size size) {
    // Feet on a spotlit floor near the bottom; the figure fills ~80% height.
    final feet = Offset(size.width / 2, size.height * 0.9);
    final scale = size.height * 0.78 / SurvivorPainter.height;
    final floor = Rect.fromCenter(center: feet, width: size.shortestSide * 0.9, height: size.shortestSide * 0.28);
    canvas.drawOval(floor, Paint()..shader = const RadialGradient(colors: [Color(0x40C9BE9F), Color(0x00C9BE9F)]).createShader(floor));
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(scale);
    // Turns to face left and right; aims up and down to show the weapon.
    final turn = math.sin(t * math.pi * 2);
    canvas.scale(turn >= 0 ? 1 : -1, 1);
    _frame
      ..walk = t * math.pi * 8
      ..stride = 0.35
      ..aim = math.sin(t * math.pi * 4) * 0.35
      ..melee = melee
      ..time = t * 9;
    SurvivorPainter.paint(canvas, _frame, gear: gear, style: style, gunLength: gunLength, gunWidth: gunWidth, gunAccent: accent);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SurvivorPreview old) => true;
}
