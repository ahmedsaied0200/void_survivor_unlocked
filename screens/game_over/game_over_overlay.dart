import 'package:flutter/material.dart';

import '../../core/config/challenge_config.dart';
import '../../core/config/story_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/void_survivor_game.dart';
import '../../widgets/neon.dart';
import '../../widgets/tip_card.dart';

/// Run summary shown after death (GDD part 19).
class GameOverOverlay extends StatefulWidget {
  const GameOverOverlay({super.key, required this.game, required this.onPlayAgain, required this.onMenu, this.onNext});

  final VoidSurvivorGame game;

  /// Null when another try is not allowed (daily dungeon out of tries).
  final VoidCallback? onPlayAgain;
  final VoidCallback onMenu;

  /// Story: plays the next stage (shown only after a clear).
  final VoidCallback? onNext;

  @override
  State<GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends State<GameOverOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _time(double s) {
    final m = s ~/ 60;
    final sec = (s % 60).floor();
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.game.runStats;
    final isRecord = r.setup.countsForBestWave && r.finalWave > r.previousBestWave && r.previousBestWave > 0;

    final story = widget.game.story;
    final result = widget.game.stageResult;
    final cleared = result != null;
    final rows = <(String, String, Color)>[
      if (story != null) ('STAGE', '${story.stage.id}  ${story.stage.title}', Palette.accent) else ('FINAL WAVE', '${r.finalWave}', Palette.accent),
      if (story != null) ('OBJECTIVE', '${(story.fraction * 100).round()}%', cleared ? Palette.toxin : Palette.red),
      ('SURVIVAL TIME', _time(r.elapsed), Palette.white),
      ('TOTAL KILLS', '${r.normalKills + r.hybridKills + r.bossesDefeated}', Palette.white),
      ('NORMAL ZOMBIES', '${r.normalKills}', Palette.textDim),
      ('HYBRID ZOMBIES', '${r.hybridKills}', Palette.blood),
      ('BOSSES DEFEATED', '${r.bossesDefeated}', Palette.amber),
      ('BEST KILL STREAK', 'x${r.bestStreak}', Palette.amber),
      if (r.weeklyReward > 0) ('WEEKLY BONUS', '+${r.weeklyReward}', Palette.toxin),
      ('COINS EARNED', '+${r.coinsEarned}', Palette.coin),
      if (r.scrapEarned > 0) ('SCRAP', '+${r.scrapEarned}', Palette.steel),
      ('XP EARNED', '+${r.xpEarned}', Palette.xp),
    ];

    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOut.transform((_c.value * 1.6).clamp(0, 1));
        return Container(
          width: double.infinity,
          height: double.infinity,
          color: Color.lerp(Colors.transparent, Palette.void0.withValues(alpha: 0.9), t),
          child: SafeArea(
            child: Opacity(
              opacity: t,
              child: LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth > 700;
                final summary = _summary(rows);
                final side = _side();
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Transform.translate(
                        offset: Offset(0, (1 - t) * -30),
                        child: Text(
                          widget.game.endReason,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: cleared ? Palette.toxin : Palette.red,
                            fontSize: wide ? 44 : 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 12,
                            shadows: const [Shadow(color: Color(0xDD000000), offset: Offset(3, 3), blurRadius: 2)],
                          ),
                        ),
                      ),
                      if (cleared && result.dungeon)
                        Text(
                          result.coins > 0 ? 'DAILY REWARD  •  +${result.coins} COINS' : 'ALREADY CLEARED TODAY',
                          style: const TextStyle(color: Palette.coin, letterSpacing: 3, fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      if (cleared && !result.dungeon) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < StoryConfig.maxStars; i++)
                              Icon(i < result.stars ? Icons.star : Icons.star_border,
                                  key: ValueKey('star-$i'), color: i < result.stars ? Palette.coin : Palette.textDim, size: wide ? 40 : 32),
                          ],
                        ),
                        Text(
                          result.firstClear
                              ? 'FIRST CLEAR  •  +${result.coins} COINS'
                              : result.newBest
                                  ? 'NEW BEST  •  +${result.coins} COINS'
                                  : 'REPLAY  •  +${result.coins} COINS',
                          style: const TextStyle(color: Palette.coin, letterSpacing: 3, fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                        if (result.stars < StoryConfig.maxStars)
                          Text(
                            result.stars < 2 ? 'Finish above half health for the next star' : 'Never drop below half health for 3 stars',
                            style: const TextStyle(color: Palette.textDim, fontSize: 11),
                          ),
                      ],
                      if (isRecord)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text('NEW PERSONAL RECORD', style: TextStyle(color: Palette.amber, letterSpacing: 4, fontWeight: FontWeight.w800)),
                        ),
                      const SizedBox(height: 14),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [Expanded(child: summary), const SizedBox(width: 14), Expanded(child: side)],
                        )
                      else ...[
                        summary,
                        const SizedBox(height: 12),
                        side,
                      ],
                      const SizedBox(height: 12),
                      const TipCard(),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 14,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          if (cleared && widget.onNext != null)
                            NeonButton(label: 'NEXT STAGE', icon: Icons.skip_next, color: Palette.toxin, large: true, onTap: widget.onNext),
                          if (widget.onPlayAgain != null && !(cleared && result.dungeon))
                            NeonButton(label: story != null ? 'RETRY' : 'PLAY AGAIN', icon: Icons.replay, large: true, onTap: widget.onPlayAgain),
                          NeonButton(
                              label: story != null ? 'BACK' : 'MAIN MENU',
                              icon: story != null ? Icons.map : Icons.home,
                              color: Palette.steel,
                              large: true,
                              onTap: widget.onMenu),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        );
      },
    );
  }

  Widget _summary(List<(String, String, Color)> rows) {
    return NeonPanel(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            _AnimatedRow(controller: _c, index: i, label: rows[i].$1, value: rows[i].$2, color: rows[i].$3),
        ],
      ),
    );
  }

  Widget _side() {
    final run = widget.game.runStats;
    final daily = widget.game.services.profile.daily.challenges;
    return Column(
      children: [
        NeonPanel(
          color: Palette.amber,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ACHIEVEMENTS UNLOCKED (${run.achievementsUnlocked.length})', style: AppTheme.label),
              const SizedBox(height: 8),
              if (run.achievementsUnlocked.isEmpty)
                const Text('None this run', style: TextStyle(color: Palette.textDim, fontSize: 12))
              else
                for (final a in run.achievementsUnlocked.take(6))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(children: [
                      const Icon(Icons.emoji_events, color: Palette.amber, size: 14),
                      const SizedBox(width: 6),
                      Expanded(child: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                    ]),
                  ),
              if (run.achievementsUnlocked.length > 6)
                Text('+${run.achievementsUnlocked.length - 6} more', style: const TextStyle(color: Palette.textDim, fontSize: 11)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        NeonPanel(
          color: Palette.toxin,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('DAILY CHALLENGES', style: AppTheme.label),
              const SizedBox(height: 8),
              for (final c in daily)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(c.completed ? Icons.check_circle : Icons.radio_button_unchecked,
                            size: 14, color: c.completed ? Palette.toxin : Palette.textDim),
                        const SizedBox(width: 6),
                        Expanded(child: Text(ChallengeConfig.describe(c), style: const TextStyle(fontSize: 12))),
                        Text('${c.progress.floor()}/${c.target}', style: const TextStyle(color: Palette.textDim, fontSize: 11)),
                      ]),
                      const SizedBox(height: 4),
                      NeonBar(value: c.fraction, color: Palette.toxin, height: 4),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnimatedRow extends StatelessWidget {
  const _AnimatedRow({required this.controller, required this.index, required this.label, required this.value, required this.color});

  final AnimationController controller;
  final int index;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final start = 0.25 + index * 0.07;
    final t = ((controller.value - start) / 0.25).clamp(0.0, 1.0);
    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset((1 - t) * 30, 0),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Text(label, style: AppTheme.label),
              const Spacer(),
              Text(value, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      ),
    );
  }
}
