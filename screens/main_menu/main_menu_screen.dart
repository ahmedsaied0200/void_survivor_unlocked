import 'package:flutter/material.dart';

import '../../core/config/base_config.dart';
import '../../core/config/challenge_config.dart';
import '../../core/config/class_config.dart';
import '../../core/config/economy_config.dart';
import '../../core/config/map_config.dart';
import '../../core/config/mode_config.dart';
import '../../core/config/story_config.dart';
import '../../core/config/weapon_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/run_setup.dart';
import '../../services/economy_service.dart';
import '../../services/game_services.dart';
import '../../services/mission_service.dart';
import '../../widgets/camp_painter.dart';
import '../../widgets/game_logo.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';
import '../achievements/achievements_screen.dart';
import '../deploy/deploy_screen.dart';
import '../gameplay/gameplay_screen.dart';
import '../loadout/loadout_screen.dart';
import '../locker/locker_screen.dart';
import '../operations/operations_screen.dart';
import '../settings/settings_screen.dart';
import '../shop/shop_screen.dart';
import '../stats/stats_screen.dart';
import '../story/story_screen.dart';
import '../skills/skills_screen.dart';
import '../crates/crate_screen.dart';
import 'daily_reward_dialog.dart';
part 'menu_camp.dart';part 'menu_side.dart';part 'start_button.dart';

/// The main menu is the survivors' camp at night. Each building opens a
/// part of the game and can be upgraded with scrap for a permanent bonus;
/// the side column starts a run and shows today's goals.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key, required this.services});
  final GameServices services;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..forward();

  /// Loops for the campfire and the radio light.
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  GameServices get s => widget.services;

  @override
  void initState() {
    super.initState();
    s.audio.playMenuMusic();
    s.refreshDaily();
    // Offer today's login reward once the menu is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && s.dailyReward.status(s.profile, DateTime.now()).canClaim) {
        DailyRewardDialog.show(context, s);
      }
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  Future<void> _open(Widget screen) async {
    s.audio.click();
    await Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => screen,
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
            child: child,
          ),
        ),
      ),
    );
    s.refreshDaily();
  }

  void _start() {
    s.audio.click();
    Navigator.of(context).push(GameplayScreen.route(s, RunSetup.fromProfile(s.profile)));
  }

  Widget _fade(int i, Widget child) {
    final start = (i * 0.12).clamp(0.0, 0.6);
    final anim = CurvedAnimation(
      parent: _intro,
      curve: Interval(start, (start + 0.5).clamp(0, 1), curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(anim),
        child: child,
      ),
    );
  }

  // ------------------------------------------------------------ layout

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) => LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 640;
                final short = box.maxHeight < 480;
                final top = _fade(0, _topBar(box.maxWidth, short));
                if (wide) {
                  return Padding(
                    padding: EdgeInsets.fromLTRB(16, short ? 6 : 12, 16, short ? 6 : 12),
                    child: Column(
                      children: [
                        top,
                        SizedBox(height: short ? 6 : 10),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: _fade(1, _camp())),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: (box.maxWidth * 0.34).clamp(250.0, 380.0),
                                child: _fade(2, SingleChildScrollView(child: _side(short))),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      top,
                      const SizedBox(height: 10),
                      _startBlock(false),
                      const SizedBox(height: 10),
                      SizedBox(height: (box.maxWidth * 1.15).clamp(320.0, 560.0), child: _camp()),
                      const SizedBox(height: 10),
                      _crates(),
                      const SizedBox(height: 10),
                      _today(),
                      const SizedBox(height: 10),
                      _operations(),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------- top bar

  Widget _topBar(double width, bool short) {
    final p = s.profile;
    final xp = s.progression.levelProgress(p);
    final roomy = width >= 760;
    final icons = [
      _iconButton(
        Icons.redeem,
        Palette.coin,
        () => DailyRewardDialog.show(context, s),
        dot: s.dailyReward.status(p, DateTime.now()).canClaim,
        key: const ValueKey('daily-button'),
      ),
      _iconButton(Icons.emoji_events, Palette.amber, () => _open(AchievementsScreen(services: s)), key: const ValueKey('awards-button')),
      _iconButton(Icons.query_stats, Palette.steel, () => _open(StatsScreen(services: s)), key: const ValueKey('stats-button')),
      _iconButton(Icons.tune, Palette.textDim, () => _open(SettingsScreen(services: s)), key: const ValueKey('settings-button')),
    ];
    final level = [
      // Level badge opens the skill tree; a dot shows unspent points.
      GestureDetector(
        key: const ValueKey('skills-button'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(SkillsScreen(services: s)),
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: p.skillPointsLeft > 0 ? Palette.toxin : Palette.xp, width: 2),
              color: const Color(0xFF1E2022),
            ),
            child: Text(
              '${p.level}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Palette.xp),
            ),
          ),
          if (p.skillPointsLeft > 0)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: const BoxDecoration(color: Palette.red, borderRadius: BorderRadius.all(Radius.circular(6))),
                child: Text('${p.skillPointsLeft}', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900)),
              ),
            ),
        ]),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (roomy)
              Text(
                p.level >= LevelConfig.maxLevel ? 'MAX LEVEL' : '${p.xp} / ${LevelConfig.xpToNext(p.level)} XP',
                maxLines: 1,
                style: const TextStyle(color: Palette.xp, fontSize: 10, fontWeight: FontWeight.w700),
              ),
            const SizedBox(height: 3),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: NeonBar(value: xp, color: Palette.xp, height: 5),
            ),
          ],
        ),
      ),
      CoinLabel(p.coins, size: 15),
      const SizedBox(width: 12),
      ScrapLabel(p.scrap, size: 15),
    ];
    if (width < 600) {
      // Narrow screens: logo and buttons on one row, progress below.
      return Column(
        children: [
          Row(
            children: [
              GameLogo(size: short ? 22 : 26),
              const Spacer(),
              ...icons,
            ],
          ),
          const SizedBox(height: 8),
          Row(children: level),
        ],
      );
    }
    return Row(
      children: [
        GameLogo(size: short ? 22 : 30),
        const SizedBox(width: 14),
        ...level,
        const SizedBox(width: 10),
        ...icons,
      ],
    );
  }

  Widget _iconButton(IconData icon, Color color, VoidCallback onTap, {bool dot = false, Key? key}) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          s.audio.click();
          onTap();
        },
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: const Color(0xCC1E2022),
            border: Border.all(color: color.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              if (dot)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: Palette.red, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

}
