import 'package:flutter/material.dart';

import '../../core/config/boss_config.dart';
import '../../core/config/enemy_config.dart';
import '../../core/config/mode_config.dart';
import '../../core/config/weapon_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/run_stats.dart';
import '../../models/statistics_model.dart';
import '../../models/weapon_model.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';

/// Permanent statistics (GDD part 20).
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.services});
  final GameServices services;

  String _time(double s) {
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = (s % 60).floor();
    return h > 0 ? '${h}h ${m}m' : '${m}m ${sec}s';
  }

  @override
  Widget build(BuildContext context) {
    final st = services.profile.stats;
    final general = <(String, String)>[
      ('TOTAL KILLS', '${st.totalKills}'),
      ('HYBRID KILLS', '${st.totalHybridKills}'),
      ('BOSSES DEFEATED', '${st.totalBossesDefeated}'),
      ('HIGHEST WAVE', '${st.highestWave}'),
      ('BEST BOSS RUSH', '${st.record(RunStats.modeBestKey(GameMode.bossRush)).round()}'),
      ('BEST HARDCORE', '${st.record(RunStats.modeBestKey(GameMode.hardcore)).round()}'),
      ('LONGEST KILL STREAK', '${st.record(RunStats.bestStreakKey).round()}'),
      ('BEST ESCORT', '${st.record(StatKeys.bestEscortCheckpoints).round()} CHECKPOINTS'),
      ('ELITE KILLS', '${st.counter(StatKeys.eliteKills)}'),
      ('MELEE KILLS', '${st.counter(StatKeys.meleeKills)}'),
      ('K9 KILLS', '${st.counter(StatKeys.companionKills)}'),
      ('AMBUSHES SURVIVED', '${st.counter(StatKeys.ambushesSurvived)}'),
      ('BLACKOUTS SURVIVED', '${st.counter(StatKeys.blackoutsSurvived)}'),
      ('WAVES CLEARED', '${st.totalWavesCleared}'),
      ('TOTAL RUNS', '${st.totalRuns}'),
      ('TOTAL DEATHS', '${st.totalDeaths}'),
      ('SURVIVAL TIME', _time(st.totalSurvivalSeconds)),
      ('COINS EARNED', '${st.totalCoinsEarned}'),
      ('GRENADES USED', '${st.totalGrenadesUsed}'),
      ('DAMAGE DEALT', st.totalDamageDealt.round().toString()),
      ('DAMAGE RECEIVED', st.totalDamageReceived.round().toString()),
    ];
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'STATISTICS'),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final wide = box.maxWidth > 700;
                  final a = _panel('GENERAL', Palette.accent, general);
                  final b = _panel('WEAPON KILLS', Palette.blood, [
                    for (final w in WeaponId.values) (WeaponConfig.defs[w]!.name, '${st.killsWith(w)}'),
                  ]);
                  final c = _panel('ZOMBIE KILLS', Palette.toxin, [
                    for (final d in EnemyConfig.defs.values) (d.name, '${st.killsOf(d.kind)}'),
                  ]);
                  final d = _panel('BOSS KILLS', Palette.amber, [
                    for (final t in BossConfig.order) (BossConfig.of(t).name, '${st.bossKillsOf(t)}'),
                  ]);
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: a),
                              const SizedBox(width: 10),
                              Expanded(child: c),
                              const SizedBox(width: 10),
                              Expanded(child: Column(children: [b, const SizedBox(height: 10), d])),
                            ],
                          )
                        : Column(children: [a, const SizedBox(height: 10), b, const SizedBox(height: 10), c, const SizedBox(height: 10), d]),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel(String title, Color c, List<(String, String)> rows) => NeonPanel(
        color: c,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTheme.label.copyWith(color: c)),
            const SizedBox(height: 8),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(child: Text(r.$1, style: const TextStyle(color: Palette.textDim, fontSize: 11, letterSpacing: 1))),
                  Text(r.$2, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                ]),
              ),
          ],
        ),
      );
}
