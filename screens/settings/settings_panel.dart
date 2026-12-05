import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../models/settings_model.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import 'controls_editor_screen.dart';

/// Audio + gameplay settings. Used in the settings screen and pause menu.
class SettingsPanel extends StatefulWidget {
  const SettingsPanel({super.key, required this.services, this.compact = false});

  final GameServices services;
  final bool compact;

  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  void _apply() {
    widget.services.audio.applySettings(widget.services.profile.settings);
    widget.services.commit();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.services.profile.settings;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _slider('MUSIC', s.musicVolume, (v) {
          s.musicVolume = v;
          _apply();
        }),
        _slider('SOUND EFFECTS', s.sfxVolume, (v) {
          s.sfxVolume = v;
          _apply();
        }, onEnd: () => widget.services.audio.click()),
        _toggle('MUTE ALL', s.muted, (v) {
          s.muted = v;
          _apply();
        }),
        _toggle('SCREEN SHAKE', s.screenShake, (v) {
          s.screenShake = v;
          _apply();
        }),
        _toggle('DAMAGE NUMBERS', s.damageNumbers, (v) {
          s.damageNumbers = v;
          _apply();
        }),
        Row(
          children: [
            const Expanded(child: Text('GORE', style: AppTheme.label)),
            for (final g in GoreLevel.values)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  key: ValueKey('gore-${g.name}'),
                  label: Text(g.name.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                  selected: s.gore == g,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    s.gore = g;
                    _apply();
                  },
                ),
              ),
          ],
        ),
        _toggle('VIBRATION', s.haptics, (v) {
          s.haptics = v;
          _apply();
          if (v) widget.services.haptics.medium();
        }),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(s.controls.isDefault ? 'TOUCH CONTROLS: DEFAULT' : 'TOUCH CONTROLS: CUSTOM${s.controls.leftHanded ? ' • LEFT-HANDED' : ''}',
                  style: AppTheme.label),
            ),
            NeonButton(
              key: const ValueKey('edit-controls'),
              label: 'CUSTOMIZE',
              dense: true,
              icon: Icons.open_with,
              onTap: () async {
                widget.services.audio.click();
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ControlsEditorScreen(services: widget.services)));
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _slider(String label, double value, ValueChanged<double> onChanged, {VoidCallback? onEnd}) {
    return Row(
      children: [
        SizedBox(width: 120, child: Text(label, style: AppTheme.label)),
        Expanded(
          child: Slider(value: value, onChanged: onChanged, onChangeEnd: onEnd == null ? null : (_) => onEnd()),
        ),
        SizedBox(
          width: 36,
          child: Text('${(value * 100).round()}', textAlign: TextAlign.right, style: const TextStyle(color: Palette.white, fontSize: 12)),
        ),
      ],
    );
  }

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(child: Text(label, style: AppTheme.label)),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
