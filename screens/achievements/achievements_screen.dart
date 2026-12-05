import 'package:flutter/material.dart';

import '../../core/config/achievement_catalog.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../models/achievement_model.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key, required this.services});
  final GameServices services;

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  AchievementCategory? _filter;

  @override
  void initState() {
    super.initState();
    // Refresh progress values (e.g. profile-derived metrics) for display.
    final s = widget.services;
    final unlocked = s.achievements.evaluate(s.profile, sink: s.profile.stats);
    if (unlocked.isNotEmpty) s.commit();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.services;
    final p = s.profile;
    final all = AchievementCatalog.all;
    final list = _filter == null ? all : all.where((a) => a.category == _filter).toList();
    final unlockedCount = s.achievements.unlockedCount(p);

    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: 'ACHIEVEMENTS',
                trailing: Text('$unlockedCount / ${all.length}',
                    style: const TextStyle(color: Palette.amber, fontWeight: FontWeight.w900, fontSize: 16)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: NeonBar(value: unlockedCount / all.length, color: Palette.amber, height: 6),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _filterButton(null, 'ALL'),
                    for (final c in AchievementCategory.values) _filterButton(c, c.label),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final cols = (box.maxWidth / 320).floor().clamp(1, 4);
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 98,
                    ),
                    itemCount: list.length,
                    itemBuilder: (context, i) => _tile(list[i]),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterButton(AchievementCategory? c, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: NeonButton(
          label: label,
          dense: true,
          color: _filter == c ? Palette.amber : Palette.textDim,
          onTap: () => setState(() => _filter = c),
        ),
      );

  Widget _tile(AchievementDef a) {
    final s = widget.services;
    final st = s.profile.achievements[a.id];
    final unlocked = st?.unlocked ?? false;
    final frac = s.achievements.fraction(s.profile, a);
    final value = st?.progress ?? 0;
    final progressText = a.metric.lowerIsBetter
        ? (value > 0 ? 'Best: ${value.toStringAsFixed(1)}s' : 'Not yet')
        : '${_short(value)} / ${_short(a.target)}';
    final c = unlocked ? Palette.amber : Palette.textDim;
    return NeonPanel(
      color: c,
      glow: unlocked,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unlocked ? Palette.amber.withValues(alpha: 0.15) : Palette.void2,
              border: Border.all(color: c),
            ),
            child: Icon(unlocked ? Icons.emoji_events : Icons.lock_outline, color: c, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w900, color: unlocked ? Palette.white : Palette.white.withValues(alpha: 0.8))),
                Text(a.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Palette.textDim, fontSize: 11)),
                const SizedBox(height: 5),
                Row(children: [
                  Expanded(child: NeonBar(value: frac, color: unlocked ? Palette.amber : Palette.accent, height: 4)),
                  const SizedBox(width: 8),
                  Text(unlocked ? 'DONE' : progressText, style: AppTheme.label.copyWith(fontSize: 9, letterSpacing: 0.5)),
                ]),
                const SizedBox(height: 2),
                Text('${a.category.label}  •  +${a.coins} coins  +${a.xp} XP',
                    style: const TextStyle(color: Palette.coin, fontSize: 9, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _short(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 10000) return '${(v / 1000).toStringAsFixed(0)}K';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.floor().toString();
  }
}
