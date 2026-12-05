import 'package:flutter/material.dart';

import '../../core/config/skill_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../services/economy_service.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';

/// Skill tree: spend a point per level across four branches; deeper skills
/// open once enough points are in their branch. Points can be taken back
/// for coins.
class SkillsScreen extends StatelessWidget {
  const SkillsScreen({super.key, required this.services});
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
              final left = p.skillPointsLeft;
              return Column(
                children: [
                  ScreenHeader(
                    title: 'SKILLS',
                    trailing: Text('$left POINT${left == 1 ? '' : 'S'}',
                        key: const ValueKey('skill-points'),
                        style: TextStyle(color: left > 0 ? Palette.toxin : Palette.textDim, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                            'One point every survivor level. Deeper skills open after ${SkillConfig.pointsPerTier} points per row in their branch.',
                            style: const TextStyle(color: Palette.textDim, fontSize: 11)),
                      ),
                      const SizedBox(width: 10),
                      NeonButton(
                        key: const ValueKey('respec'),
                        label: 'RESET • ${services.economy.respecPrice(p)}',
                        dense: true,
                        icon: Icons.restart_alt,
                        color: p.skillPointsSpent > 0 ? Palette.coin : Palette.textDim,
                        enabled: p.skillPointsSpent > 0,
                        onTap: () => _respec(context),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) {
                      final cols = box.maxWidth >= 900 ? 4 : (box.maxWidth >= 560 ? 2 : 1);
                      final w = (box.maxWidth - 32 - (cols - 1) * 10) / cols;
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [for (final b in SkillConfig.branches) SizedBox(width: w, child: _branch(b))],
                        ),
                      );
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

  Widget _branch(BranchDef b) {
    final p = services.profile;
    return NeonPanel(
      color: b.color,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text(b.name, style: TextStyle(color: b.color, fontWeight: FontWeight.w900, letterSpacing: 2)),
            const Spacer(),
            Text('${p.branchPoints(b.branch)} PTS', style: AppTheme.label.copyWith(fontSize: 9)),
          ]),
          const SizedBox(height: 8),
          for (final d in SkillConfig.inBranch(b.branch)) _skill(d, b.color),
        ],
      ),
    );
  }

  Widget _skill(SkillDef d, Color color) {
    final p = services.profile;
    final rank = p.skillRank(d.id);
    final need = d.tier * SkillConfig.pointsPerTier;
    final open = p.branchPoints(d.branch) >= need;
    final maxed = rank >= SkillConfig.maxRank;
    final can = services.economy.canLearn(p, d.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: open ? 1 : 0.45,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0x66151718),
            border: Border(left: BorderSide(color: rank > 0 ? color : Palette.panelBorder, width: 3)),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1)),
                const SizedBox(height: 2),
                Text(
                  !open
                      ? 'Needs $need points in this branch'
                      : rank == 0
                          ? d.describe(1)
                          : maxed
                              ? d.describe(rank)
                              : '${d.describe(rank)}  →  ${d.describe(rank + 1)}',
                  style: TextStyle(color: open ? Palette.white : Palette.textDim, fontSize: 10),
                ),
                const SizedBox(height: 4),
                Row(children: [
                  for (var i = 0; i < SkillConfig.maxRank; i++)
                    Container(width: 14, height: 4, margin: const EdgeInsets.only(right: 3), color: i < rank ? color : Palette.void2),
                ]),
              ]),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              key: ValueKey('learn-${d.id.name}'),
              onTap: can
                  ? () {
                      if (services.economy.learnSkill(p, d.id)) {
                        services.audio.purchase();
                        services.commit();
                      }
                    }
                  : null,
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: can ? color.withValues(alpha: 0.25) : Colors.transparent,
                  border: Border.all(color: can ? color : Palette.panelBorder),
                ),
                child: Icon(maxed ? Icons.check : (open ? Icons.add : Icons.lock), size: 18, color: can ? Palette.white : Palette.textDim),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _respec(BuildContext context) async {
    final p = services.profile;
    final price = services.economy.respecPrice(p);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Palette.void1,
        title: const Text('RESET SKILLS?'),
        content: Text('All ${p.skillPointsSpent} points come back to spend again. Costs $price coins.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('CANCEL')),
          TextButton(key: const ValueKey('confirm-respec'), onPressed: () => Navigator.of(context).pop(true), child: const Text('RESET')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final r = services.economy.respecSkills(p);
    if (r == PurchaseResult.ok) {
      services.audio.purchase();
      services.commit();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r == PurchaseResult.notEnoughCoins ? 'Not enough coins' : 'Nothing to reset')));
    }
  }
}
