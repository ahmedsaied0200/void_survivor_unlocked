import 'package:flutter/material.dart';

import '../../core/config/enemy_config.dart';
import '../../core/config/map_config.dart';
import '../../core/config/story_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/run_setup.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';
import '../gameplay/gameplay_screen.dart';

/// Story mode: 5 chapters of 6 stages, each with its own objective and up
/// to 3 stars. Clearing a stage opens the next.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key, required this.services});
  final GameServices services;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  late int _chapter = _currentChapter();

  /// Chapter of the first stage not yet cleared.
  int _currentChapter() {
    final p = widget.services.profile;
    for (final s in StoryConfig.stages) {
      if ((p.storyStars[s.id] ?? 0) == 0) return s.chapter;
    }
    return StoryConfig.chapters.length - 1;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: widget.services,
            builder: (context, _) {
              final p = widget.services.profile;
              final ch = StoryConfig.chapters[_chapter];
              return Column(
                children: [
                  ScreenHeader(
                    title: 'STORY',
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.star, color: Palette.coin, size: 18),
                      const SizedBox(width: 4),
                      Text('${p.totalStoryStars}/${StoryConfig.stages.length * StoryConfig.maxStars}',
                          style: const TextStyle(color: Palette.coin, fontWeight: FontWeight.w900)),
                    ]),
                  ),
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (var i = 0; i < StoryConfig.chapters.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _chapterChip(i),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                    child: Row(children: [
                      Text('CHAPTER ${_chapter + 1}: ${ch.name}', style: TextStyle(color: ch.color, fontWeight: FontWeight.w900, letterSpacing: 2)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(ch.subtitle, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Palette.textDim, fontSize: 11))),
                    ]),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final s in StoryConfig.chapter(_chapter)) _stageCard(s),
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

  Widget _chapterChip(int i) {
    final p = widget.services.profile;
    final c = StoryConfig.chapters[i];
    final first = StoryConfig.chapter(i).first;
    final open = p.storyUnlocked(first.id);
    final sel = i == _chapter;
    final stars = StoryConfig.chapter(i).fold<int>(0, (a, s) => a + (p.storyStars[s.id] ?? 0));
    return GestureDetector(
      onTap: open ? () => setState(() => _chapter = i) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: sel ? c.color.withValues(alpha: 0.2) : Palette.panel,
          border: Border.all(color: sel ? c.color : Palette.panelBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (!open) const Icon(Icons.lock, size: 13, color: Palette.textDim),
          if (!open) const SizedBox(width: 4),
          Text('${i + 1}. ${c.name}', style: TextStyle(color: open ? c.color : Palette.textDim, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1)),
          if (open) ...[
            const SizedBox(width: 6),
            Text('$stars★', style: const TextStyle(color: Palette.coin, fontSize: 11)),
          ],
        ]),
      ),
    );
  }

  Widget _stageCard(StageDef s) {
    final p = widget.services.profile;
    final open = p.storyUnlocked(s.id);
    final stars = p.storyStars[s.id] ?? 0;
    final color = StoryConfig.chapters[s.chapter].color;
    return GestureDetector(
      key: ValueKey('stage-${s.id}'),
      onTap: open ? () => _brief(s) : null,
      child: SizedBox(
        width: 200,
        child: Opacity(
          opacity: open ? 1 : 0.45,
          child: NeonPanel(
            color: stars > 0 ? color : Palette.textDim,
            glow: open && stars == 0,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text('${s.id}', style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1))),
                  if (!open) const Icon(Icons.lock, size: 15, color: Palette.textDim),
                ]),
                const SizedBox(height: 4),
                Text(_objective(s), maxLines: 2, style: const TextStyle(color: Palette.white, fontSize: 10, height: 1.3)),
                const SizedBox(height: 4),
                Row(children: [
                  for (var i = 0; i < StoryConfig.maxStars; i++)
                    Icon(i < stars ? Icons.star : Icons.star_border, size: 16, color: i < stars ? Palette.coin : Palette.textDim),
                  const Spacer(),
                  Text(MapConfig.of(s.map).name, style: AppTheme.label.copyWith(fontSize: 8)),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _objective(StageDef s) => StoryConfig.objective(s, kindName: (k) => '${EnemyConfig.of(k).name}S');

  Future<void> _brief(StageDef s) async {
    final p = widget.services.profile;
    final stars = p.storyStars[s.id] ?? 0;
    final color = StoryConfig.chapters[s.chapter].color;
    widget.services.audio.click();
    final play = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: NeonPanel(
            color: color,
            glow: true,
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('STAGE ${s.id}', style: AppTheme.label.copyWith(color: color)),
                  Text(s.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 3)),
                  const SizedBox(height: 6),
                  Text(s.brief, style: const TextStyle(color: Palette.textDim, fontStyle: FontStyle.italic, fontSize: 12)),
                  const SizedBox(height: 10),
                  _row('OBJECTIVE', _objective(s)),
                  _row('MAP', MapConfig.of(s.map).name),
                  _row('STARTS AT', 'WAVE ${s.startWave}'),
                  _row('REWARD', stars == 0 ? '${s.reward} COINS' : '${(s.reward * StoryConfig.replayReward).round()} COINS (REPLAY)'),
                  const SizedBox(height: 6),
                  const Text('★ Clear   ★★ Finish above half health   ★★★ Never drop below half health',
                      style: TextStyle(color: Palette.coin, fontSize: 10)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 10, runSpacing: 8, children: [
                    NeonButton(key: const ValueKey('play-stage'), label: 'PLAY', icon: Icons.play_arrow, color: Palette.toxin, onTap: () => Navigator.of(context).pop(true)),
                    NeonButton(label: 'BACK', color: Palette.steel, onTap: () => Navigator.of(context).pop(false)),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (play == true && mounted) {
      await Navigator.of(context).push(GameplayScreen.route(widget.services, RunSetup.story(s)));
      if (mounted) setState(() => _chapter = _currentChapter());
    }
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 90, child: Text(k, style: AppTheme.label.copyWith(fontSize: 10))),
          Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
        ]),
      );
}
