import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/config/map_config.dart';
import '../../core/config/mode_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/run_setup.dart';
import '../../game/run_stats.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';
import '../gameplay/gameplay_screen.dart';

/// Pick the game mode and the map, then start the run.
class DeployScreen extends StatelessWidget {
  const DeployScreen({super.key, required this.services});
  final GameServices services;

  void _start(BuildContext context) {
    services.audio.click();
    Navigator.of(context).pushReplacement(GameplayScreen.route(services, RunSetup.fromProfile(services.profile)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: services,
            builder: (context, _) {
              final p = services.profile;
              final setup = RunSetup.fromProfile(p);
              return Column(
                children: [
                  ScreenHeader(
                    title: 'DEPLOY',
                    trailing: NeonButton(
                      label: 'START',
                      icon: Icons.play_arrow,
                      color: Palette.blood,
                      onTap: () => _start(context),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) {
                      const pad = 16.0, gap = 10.0;
                      final cols = box.maxWidth >= 760 ? 4 : (box.maxWidth >= 420 ? 2 : 1);
                      final cardW = (box.maxWidth - pad * 2 - gap * (cols - 1)) / cols;
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(pad, 4, pad, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('GAME MODE', style: AppTheme.label),
                            const SizedBox(height: 8),
                            Wrap(spacing: gap, runSpacing: gap, children: [
                              for (final m in GameMode.values) _modeCard(m, cardW, setup.mode == m),
                            ]),
                            if (setup.mode == GameMode.weekly) ...[
                              const SizedBox(height: 10),
                              _weeklyPanel(setup),
                            ],
                            const SizedBox(height: 16),
                            const Text('BATTLEGROUND', style: AppTheme.label),
                            const SizedBox(height: 8),
                            Wrap(spacing: gap, runSpacing: gap, children: [
                              for (final m in MapId.values) _mapCard(m, cardW, setup.map == m),
                            ]),
                          ],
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

  Widget _modeCard(GameMode mode, double width, bool selected) {
    final p = services.profile;
    final d = ModeConfig.of(mode);
    final unlocked = services.cosmetics.modeUnlocked(p, mode);
    final best = p.stats.record(RunStats.modeBestKey(mode)).round();
    return _SelectCard(
      width: width,
      color: d.color,
      selected: selected,
      locked: !unlocked,
      lockText: 'REACH WAVE ${d.unlockWave} IN SURVIVAL',
      title: d.name,
      tagline: d.tagline,
      description: d.description,
      footer: best > 0 ? 'BEST: WAVE $best' : null,
      onTap: () {
        p.selectedMode = mode;
        services.audio.click();
        services.commit();
      },
    );
  }

  Widget _mapCard(MapId id, double width, bool selected) {
    final p = services.profile;
    final d = MapConfig.of(id);
    final unlocked = services.cosmetics.mapUnlocked(p, id);
    return _SelectCard(
      width: width,
      color: d.accent,
      selected: selected,
      locked: !unlocked,
      lockText: 'REACH WAVE ${d.unlockWave} IN SURVIVAL',
      title: d.name,
      tagline: d.tagline,
      description: d.description,
      preview: CustomPaint(painter: _MapPreviewPainter(d)),
      onTap: () {
        p.selectedMap = id;
        services.audio.click();
        services.commit();
      },
    );
  }

  Widget _weeklyPanel(RunSetup setup) {
    final p = services.profile;
    final color = ModeConfig.of(GameMode.weekly).color;
    final days = ModeConfig.daysLeftInWeek(DateTime.now());
    return NeonPanel(
      color: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text("THIS WEEK'S RULES", style: AppTheme.label.copyWith(color: color)),
              Text('NEW RULES IN $days ${days == 1 ? 'DAY' : 'DAYS'}', style: AppTheme.label.copyWith(fontSize: 9)),
            ],
          ),
          const SizedBox(height: 8),
          for (final m in setup.mutators)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text.rich(TextSpan(children: [
                TextSpan(
                    text: '${ModeConfig.mutator(m).name}  ',
                    style: const TextStyle(color: Palette.white, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1.5)),
                TextSpan(text: ModeConfig.mutator(m).description, style: const TextStyle(color: Palette.textDim, fontSize: 12)),
              ])),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(p.weeklyClaimed ? Icons.check_circle : Icons.flag, size: 16, color: p.weeklyClaimed ? Palette.toxin : Palette.coin),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  p.weeklyClaimed
                      ? 'BONUS COLLECTED  •  BEST THIS WEEK: WAVE ${p.weeklyBest}'
                      : 'REACH WAVE ${ModeConfig.weeklyTargetWave} FOR +${ModeConfig.weeklyRewardCoins} COINS  •  BEST: WAVE ${p.weeklyBest}',
                  style: TextStyle(color: p.weeklyClaimed ? Palette.toxin : Palette.coin, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SelectCard extends StatelessWidget {
  const _SelectCard({
    required this.width,
    required this.color,
    required this.selected,
    required this.locked,
    required this.lockText,
    required this.title,
    required this.tagline,
    required this.description,
    required this.onTap,
    this.preview,
    this.footer,
  });

  final double width;
  final Color color;
  final bool selected;
  final bool locked;
  final String lockText;
  final String title;
  final String tagline;
  final String description;
  final VoidCallback onTap;
  final Widget? preview;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: locked ? null : onTap,
      child: SizedBox(
        width: width,
        child: Opacity(
          opacity: locked ? 0.5 : 1,
          child: NeonPanel(
            color: selected ? color : Palette.textDim,
            glow: selected,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (preview != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: SizedBox(height: 54, width: double.infinity, child: preview),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 14)),
                    ),
                  ),
                  if (selected) const Icon(Icons.check_circle, color: Palette.toxin, size: 16),
                  if (locked) const Icon(Icons.lock, color: Palette.textDim, size: 16),
                ]),
                Text(tagline.toUpperCase(), style: AppTheme.label.copyWith(fontSize: 9)),
                const SizedBox(height: 6),
                Text(locked ? lockText : description,
                    style: TextStyle(color: locked ? Palette.amber : Palette.white, fontSize: 11.5, height: 1.3)),
                if (footer != null && !locked) ...[
                  const SizedBox(height: 6),
                  Text(footer!, style: AppTheme.label.copyWith(fontSize: 9, color: Palette.coin)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiny top-down sketch of a map: its floor colours plus typical cover.
class _MapPreviewPainter extends CustomPainter {
  _MapPreviewPainter(this.map);
  final MapDef map;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect, Paint()..shader = LinearGradient(colors: [map.floorDark, map.floorLight]).createShader(rect));
    final rnd = math.Random(map.id.index + 5);
    final p = Paint();
    Offset at() => Offset(rnd.nextDouble() * size.width, 8 + rnd.nextDouble() * (size.height - 16));
    switch (map.id) {
      case MapId.compound:
        for (var i = 0; i < 5; i++) {
          final c = at();
          p.color = const Color(0xFF6B5638);
          canvas.drawRect(Rect.fromCenter(center: c, width: 12, height: 12), p);
        }
        p.color = const Color(0xFF8E2A1E);
        for (var i = 0; i < 4; i++) {
          canvas.drawCircle(at(), 4, p);
        }
      case MapId.street:
        p.color = const Color(0xFFB89A3A).withValues(alpha: 0.7);
        for (double x = 4; x < size.width; x += 22) {
          canvas.drawRect(Rect.fromLTWH(x, size.height / 2 - 1, 12, 2), p);
        }
        const bodies = [Color(0xFF4A2E28), Color(0xFF2F3A42), Color(0xFF4A4A44)];
        for (var i = 0; i < 4; i++) {
          p.color = bodies[i % 3];
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at(), width: 26, height: 12), const Radius.circular(3)), p);
        }
        p.color = const Color(0xFF8E2A1E);
        for (var i = 0; i < 6; i++) {
          canvas.drawCircle(at(), 3.5, p);
        }
      case MapId.hospital:
        p
          ..color = const Color(0x33000000)
          ..strokeWidth = 1;
        for (double x = 0; x < size.width; x += 10) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
        }
        for (double y = 0; y < size.height; y += 10) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
        }
        p.color = Palette.toxin.withValues(alpha: 0.6);
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(at(), 8, p);
        }
        p.color = const Color(0xFF9AA19A);
        for (var i = 0; i < 3; i++) {
          canvas.drawRect(Rect.fromCenter(center: at(), width: 40, height: 5), p);
        }
      case MapId.forest:
        for (var i = 0; i < 12; i++) {
          p.color = Color.lerp(const Color(0xFF26331C), const Color(0xFF4A5C30), rnd.nextDouble())!;
          canvas.drawCircle(at(), 7 + rnd.nextDouble() * 5, p);
        }
        p.color = const Color(0x55C8D0C8);
        canvas.drawRect(Rect.fromLTWH(0, size.height * 0.3, size.width, size.height * 0.3), p);
    }
    // Dark edge like the in-game vignette.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0x00000000), Color(0x66000000)], stops: [0.6, 1], radius: 1.1)
              .createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _MapPreviewPainter old) => old.map != map;
}
