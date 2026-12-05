import 'package:flutter/material.dart';

import '../../core/config/daily_reward_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';

/// Seven-day login reward track with a claim button.
class DailyRewardDialog extends StatefulWidget {
  const DailyRewardDialog({super.key, required this.services});
  final GameServices services;

  static Future<void> show(BuildContext context, GameServices services) => showDialog<void>(
        context: context,
        barrierColor: const Color(0xCC000000),
        builder: (_) => DailyRewardDialog(services: services),
      );

  @override
  State<DailyRewardDialog> createState() => _DailyRewardDialogState();
}

class _DailyRewardDialogState extends State<DailyRewardDialog> {
  (int, int)? _claimed;

  void _claim() {
    final s = widget.services;
    final r = s.dailyReward.claim(s.profile, DateTime.now());
    if (r == null) return;
    s.audio.achievement();
    s.haptics.medium();
    s.commit(immediate: true);
    setState(() => _claimed = r);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.services;
    final status = s.dailyReward.status(s.profile, DateTime.now());
    final claimed = _claimed;
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: NeonPanel(
              color: Palette.coin,
              glow: true,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('DAILY SUPPLY DROP',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 4, color: Palette.white)),
                  const SizedBox(height: 4),
                  Text(
                    status.canClaim
                        ? 'COME BACK EVERY DAY. MISSING A DAY RESTARTS THE TRACK.'
                        : 'NEXT DROP TOMORROW  •  STREAK: ${status.streak} ${status.streak == 1 ? 'DAY' : 'DAYS'}',
                    textAlign: TextAlign.center,
                    style: AppTheme.label.copyWith(fontSize: 9.5),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      for (var i = 0; i < DailyRewardConfig.days; i++)
                        _day(
                          i,
                          done: i < status.dayIndex || (!status.canClaim && i == status.dayIndex),
                          today: status.canClaim && i == status.dayIndex,
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (claimed != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        '+${claimed.$1} COINS${claimed.$2 > 0 ? '   +${claimed.$2} ${claimed.$2 == 1 ? 'GRENADE' : 'GRENADES'}' : ''}',
                        style: const TextStyle(color: Palette.coin, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 2),
                      ),
                    ),
                  if (status.canClaim)
                    NeonButton(label: 'CLAIM', icon: Icons.redeem, color: Palette.coin, large: true, onTap: _claim)
                  else
                    NeonButton(label: 'CLOSE', color: Palette.steel, onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _day(int i, {required bool done, required bool today}) {
    final coins = DailyRewardConfig.coins[i];
    final grenades = DailyRewardConfig.grenades[i];
    final color = done ? Palette.toxin : (today ? Palette.coin : Palette.textDim);
    return Container(
      width: 66,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: today ? const Color(0x33D4AE45) : const Color(0xFF1A1C1D),
        border: Border.all(color: color.withValues(alpha: today || done ? 0.9 : 0.35), width: today ? 1.5 : 1),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('DAY ${i + 1}', style: AppTheme.label.copyWith(fontSize: 8.5, color: color)),
          const SizedBox(height: 4),
          Icon(done ? Icons.check_circle : Icons.paid, color: color, size: 20),
          const SizedBox(height: 4),
          Text('$coins', style: TextStyle(color: done ? Palette.textDim : Palette.white, fontWeight: FontWeight.w900, fontSize: 13)),
          Text(grenades > 0 ? '+$grenades GRENADE${grenades > 1 ? 'S' : ''}' : ' ',
              style: TextStyle(color: Palette.amber.withValues(alpha: done ? 0.5 : 1), fontSize: 7.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
