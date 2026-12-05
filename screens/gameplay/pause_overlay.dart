import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';
import '../../game/void_survivor_game.dart';
import '../../widgets/neon.dart';
import '../settings/settings_panel.dart';

class PauseOverlay extends StatefulWidget {
  const PauseOverlay({super.key, required this.game, required this.onQuit});

  final VoidSurvivorGame game;
  final Future<void> Function() onQuit;

  @override
  State<PauseOverlay> createState() => _PauseOverlayState();
}

class _PauseOverlayState extends State<PauseOverlay> {
  bool _confirmQuit = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Palette.void0.withValues(alpha: 0.82),
      alignment: Alignment.center,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: NeonPanel(
            glow: true,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('PAUSED', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 8)),
                const SizedBox(height: 4),
                Text('WAVE ${g.waves.wave}  •  ${g.runStats.coinsEarned} COINS  •  ${g.runStats.normalKills + g.runStats.hybridKills} KILLS',
                    style: const TextStyle(color: Palette.textDim, fontSize: 11, letterSpacing: 2)),
                const SizedBox(height: 16),
                SettingsPanel(services: g.services, compact: true),
                const SizedBox(height: 16),
                if (!_confirmQuit)
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      NeonButton(label: 'RESUME', icon: Icons.play_arrow, onTap: g.resumeRun),
                      NeonButton(
                        label: 'QUIT RUN',
                        icon: Icons.exit_to_app,
                        color: Palette.red,
                        onTap: () => setState(() => _confirmQuit = true),
                      ),
                    ],
                  )
                else ...[
                  const Text(
                    'Quitting ends the run. Earned coins and XP are kept, but your shield is lost.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Palette.amber, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    children: [
                      NeonButton(label: 'CANCEL', onTap: () => setState(() => _confirmQuit = false)),
                      NeonButton(label: 'END RUN', color: Palette.red, onTap: widget.onQuit),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
