import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

import '../../core/config/story_config.dart';
import '../../game/run_setup.dart';
import '../../game/void_survivor_game.dart';
import '../../services/game_services.dart';
import '../game_over/game_over_overlay.dart';
import '../../widgets/tip_card.dart';
import 'pause_overlay.dart';
import 'perk_overlay.dart';

/// Hosts one run. A raw pointer [Listener] feeds [TouchControls] so
/// joystick + fire + grenade work simultaneously with exact multi-touch.
class GameplayScreen extends StatefulWidget {
  const GameplayScreen({super.key, required this.services, required this.setup});

  final GameServices services;
  final RunSetup setup;

  static Route<void> route(GameServices services, RunSetup setup) => PageRouteBuilder(
        pageBuilder: (_, _, _) => GameplayScreen(services: services, setup: setup),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      );

  @override
  State<GameplayScreen> createState() => GameplayScreenState();
}

class GameplayScreenState extends State<GameplayScreen> {
  late VoidSurvivorGame _game;

  /// The running game (tests drive it directly).
  @visibleForTesting
  VoidSurvivorGame get game => _game;

  @override
  void initState() {
    super.initState();
    widget.services.refreshDaily();
    _game = VoidSurvivorGame(services: widget.services, setup: widget.setup);
  }

  void _toMenu() {
    widget.services.audio.playMenuMusic();
    Navigator.of(context).pop();
  }

  void _playAgain() {
    Navigator.of(context).pushReplacement(GameplayScreen.route(widget.services, widget.setup));
  }

  /// Retry; for the daily dungeon only while tries are left (uses one).
  VoidCallback? get _retry {
    final setup = widget.setup;
    if (!setup.isDungeon) return _playAgain;
    final d = widget.services.dungeon;
    if (!d.canPlay(widget.services.profile, setup.dungeonDay)) return null;
    return () {
      if (d.startAttempt(widget.services.profile, setup.dungeonDay)) {
        widget.services.commit();
        _playAgain();
      } else {
        _toMenu();
      }
    };
  }

  /// Story: the stage after this one, once it is unlocked.
  VoidCallback? get _next {
    if (!widget.setup.isStory) return null;
    final s = widget.setup.stage;
    final n = s == null ? null : StoryConfig.next(s);
    if (n == null || !widget.services.profile.storyUnlocked(n.id)) return null;
    return () => Navigator.of(context).pushReplacement(GameplayScreen.route(widget.services, RunSetup.story(n)));
  }

  @override
  Widget build(BuildContext context) {
    final touch = _game.touch;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _game.pauseRun();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (_game.paused || _game.isRunOver) return;
            touch.pointerDown(e.pointer, e.localPosition);
          },
          onPointerMove: (e) => touch.pointerMove(e.pointer, e.localPosition),
          onPointerUp: (e) => touch.pointerUp(e.pointer),
          onPointerCancel: (e) => touch.pointerUp(e.pointer),
          child: GameWidget<VoidSurvivorGame>(
            game: _game,
            loadingBuilder: (_) => const LoadingTipScreen(),
            overlayBuilderMap: {
              GameOverlays.pause: (context, game) => PauseOverlay(
                    game: game,
                    onQuit: () async {
                      await game.abandonRun();
                      if (mounted) _toMenu();
                    },
                  ),
              GameOverlays.perks: (context, game) => PerkOverlay(
                    wave: game.waves.wave,
                    choices: game.perkChoices,
                    stacksOf: game.mods.stacks,
                    onPick: game.choosePerk,
                  ),
              GameOverlays.gameOver: (context, game) => GameOverOverlay(
                    game: game,
                    onPlayAgain: _retry,
                    onMenu: _toMenu,
                    onNext: _next,
                  ),
            },
          ),
        ),
      ),
    );
  }
}
