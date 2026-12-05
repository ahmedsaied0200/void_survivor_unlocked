import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config/base_config.dart';
import '../../core/config/challenge_config.dart';
import '../../core/config/dungeon_config.dart';
import '../../core/config/map_config.dart';
import '../../core/config/mode_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/run_setup.dart';
import '../../models/challenge_model.dart';
import '../../services/game_services.dart';
import '../../services/mission_service.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';
import '../gameplay/gameplay_screen.dart';

/// Radio tower: today's daily dungeon and this week's mission chain.
class OperationsScreen extends StatefulWidget {
  const OperationsScreen({super.key, required this.services});
  final GameServices services;

  @override
  State<OperationsScreen> createState() => _OperationsScreenState();
}

class _OperationsScreenState extends State<OperationsScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    widget.services.refreshDaily();
    // Keeps the reset countdown moving.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  static const _dungeonColor = Color(0xFFB0485A);
  static const _missionColor = Color(0xFF7FC8E8);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: widget.services,
            builder: (context, _) => Column(
              children: [
                ScreenHeader(title: 'OPERATIONS', trailing: CoinLabel(widget.services.profile.coins, size: 18)),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final wide = box.maxWidth > 760;
                      final dungeon = _dungeon();
                      final missions = _missions();
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: dungeon),
                                  const SizedBox(width: 12),
                                  Expanded(child: missions),
                                ],
                              )
                            : Column(children: [dungeon, const SizedBox(height: 12), missions]),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _hm(Duration d) => '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';

  Widget _dungeon() {
    final s = widget.services;
    final p = s.profile;
    final now = DateTime.now();
    final day = s.dungeon.today(now);
    final d = DungeonConfig.forDay(day);
    final unlocked = s.dungeon.unlocked(p);
    final cleared = s.dungeon.cleared(p, day);
    final tries = s.dungeon.triesLeft(p, day);
    final canPlay = s.dungeon.canPlay(p, day);
    final status = !unlocked
        ? 'LOCKED • REACH WAVE ${DungeonConfig.unlockWave} IN SURVIVAL'
        : cleared
        ? 'CLEARED TODAY'
        : tries == 0
        ? 'NO TRIES LEFT TODAY'
        : 'WIN TO EARN THE REWARD';
    return NeonPanel(
      color: _dungeonColor,
      glow: canPlay,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.door_back_door, color: _dungeonColor, size: 18),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'DAILY DUNGEON',
                  style: TextStyle(color: _dungeonColor, fontWeight: FontWeight.w900, letterSpacing: 2),
                ),
              ),
              Text('NEW IN ${_hm(s.dungeon.untilReset(now))}', style: AppTheme.label.copyWith(fontSize: 9)),
            ],
          ),
          const SizedBox(height: 8),
          _kv('MAP', MapConfig.of(d.map).name),
          _kv('OBJECTIVE', 'CLEAR ${DungeonConfig.wavesToClear} WAVES FROM WAVE ${d.startWave}'),
          _kv('REWARD', '${DungeonConfig.rewardCoins} COINS + ${ScrapConfig.dungeonClear} SCRAP'),
          const SizedBox(height: 6),
          const Text('TODAY\'S RULES', style: AppTheme.label),
          const SizedBox(height: 4),
          for (final r in d.rules)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber, size: 14, color: Palette.amber),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${ModeConfig.mutator(r).name}  ',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                          ),
                          TextSpan(
                            text: ModeConfig.mutator(r).description,
                            style: const TextStyle(color: Palette.textDim, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < DungeonConfig.triesPerDay; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    i < tries ? Icons.favorite : Icons.favorite_border,
                    size: 16,
                    color: i < tries ? _dungeonColor : Palette.textDim,
                  ),
                ),
              const SizedBox(width: 4),
              Text('$tries/${DungeonConfig.triesPerDay} TRIES', style: AppTheme.label.copyWith(fontSize: 10)),
              const Spacer(),
              NeonButton(
                key: const ValueKey('play-dungeon'),
                label: 'ENTER',
                icon: Icons.play_arrow,
                dense: true,
                color: canPlay ? _dungeonColor : Palette.textDim,
                enabled: canPlay,
                onTap: canPlay ? () => _enterDungeon(d) : null,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(status, style: TextStyle(color: cleared ? Palette.toxin : Palette.textDim, fontSize: 10, letterSpacing: 1)),
        ],
      ),
    );
  }

  Future<void> _enterDungeon(DungeonDef d) async {
    final s = widget.services;
    if (!s.dungeon.startAttempt(s.profile, d.day)) return;
    s.commit();
    s.audio.click();
    await Navigator.of(context).push(GameplayScreen.route(s, RunSetup.dungeon(d)));
    if (mounted) setState(() {});
  }

  Widget _missions() {
    final s = widget.services;
    final p = s.profile;
    final m = p.missions;
    final current = m.current;
    final daysLeft = ModeConfig.daysLeftInWeek(DateTime.now());
    return NeonPanel(
      color: _missionColor,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.radar, color: _missionColor, size: 18),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'WEEKLY MISSIONS',
                  style: TextStyle(color: _missionColor, fontWeight: FontWeight.w900, letterSpacing: 2),
                ),
              ),
              Text('$daysLeft DAY${daysLeft == 1 ? '' : 'S'} LEFT', style: AppTheme.label.copyWith(fontSize: 9)),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < MissionConfig.chainLength; i++) _missionRow(i, m.step, i == m.step ? current : null),
          const Divider(color: Palette.panelBorder, height: 16),
          Row(
            children: [
              Icon(s.missions.chainDone(p) ? Icons.check_circle : Icons.card_giftcard, size: 16, color: Palette.coin),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.missions.chainDone(p)
                      ? 'CHAIN COMPLETE • NEW MISSIONS ON MONDAY'
                      : 'FINISH ALL ${MissionConfig.chainLength}: +${MissionConfig.finalCoins} COINS  +${MissionConfig.finalScrap} SCRAP',
                  style: const TextStyle(color: Palette.coin, fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _missionRow(int i, int step, ChallengeInstance? current) {
    final done = i < step;
    final active = i == step && current != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: done || active ? 1 : 0.45,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? _missionColor : Colors.transparent,
                border: Border.all(color: active || done ? _missionColor : Palette.textDim),
              ),
              child: done
                  ? const Icon(Icons.check, size: 14, color: Palette.void0)
                  : Text(
                      '${i + 1}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: active ? _missionColor : Palette.textDim),
                    ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    done
                        ? 'MISSION ${i + 1} COMPLETE'
                        : active
                        ? ChallengeConfig.describe(current)
                        : 'Locked until mission $i is done',
                    style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.w800 : FontWeight.w500),
                  ),
                  if (active) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: NeonBar(value: current.fraction, color: _missionColor, height: 5),
                        ),
                        const SizedBox(width: 8),
                        Text('${current.progress.floor()}/${current.target}', style: const TextStyle(color: Palette.textDim, fontSize: 10)),
                      ],
                    ),
                  ],
                  Text(
                    '+${MissionConfig.coinsFor(i)} coins  +${MissionConfig.scrapFor(i)} scrap',
                    style: const TextStyle(color: Palette.textDim, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 84, child: Text(k, style: AppTheme.label.copyWith(fontSize: 10))),
        Expanded(
          child: Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        ),
      ],
    ),
  );
}
