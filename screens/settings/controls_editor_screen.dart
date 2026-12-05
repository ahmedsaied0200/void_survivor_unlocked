import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../game/input/controls_layout.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';

/// Drag the touch controls where they feel right, resize them, or flip the
/// whole layout for left-handed play. Works on a draft; SAVE applies it
/// (also to a run in progress).
class ControlsEditorScreen extends StatefulWidget {
  const ControlsEditorScreen({super.key, required this.services});
  final GameServices services;

  @override
  State<ControlsEditorScreen> createState() => _ControlsEditorScreenState();
}

class _ControlsEditorScreenState extends State<ControlsEditorScreen> {
  late final ControlsCustom _draft = widget.services.profile.settings.controls.copy();
  ControlButton _selected = ControlButton.fire;

  static const _labels = {
    ControlButton.joystick: 'MOVE',
    ControlButton.fire: 'FIRE',
    ControlButton.grenade: 'GRENADE',
    ControlButton.reload: 'RELOAD',
    ControlButton.weapon: 'SWAP',
  };

  static const _colors = {
    ControlButton.joystick: Palette.accent,
    ControlButton.fire: Palette.blood,
    ControlButton.grenade: Palette.amber,
    ControlButton.reload: Palette.accent,
    ControlButton.weapon: Palette.steel,
  };

  void _save() {
    widget.services.profile.settings.controls.assign(_draft);
    widget.services.commit();
    widget.services.audio.click();
    Navigator.of(context).pop();
  }

  void _move(ControlButton b, Offset center, Size size) {
    final p = _draft.of(b);
    setState(() {
      _draft.buttons[b] = p.copyWith(
        x: (center.dx / size.width).clamp(0.0, 1.0),
        y: (center.dy / size.height).clamp(0.0, 1.0),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.void0,
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final layout = ControlsLayout.compute(size, custom: _draft);
        final zone = layout.joystickZone;
        return Stack(
          children: [
            // Movement zone hint.
            Positioned.fromRect(
              rect: zone,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    color: Palette.accent.withValues(alpha: 0.04),
                    border: Border.all(color: Palette.accent.withValues(alpha: 0.15)),
                  ),
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('TOUCH ANYWHERE HERE TO MOVE', style: AppTheme.label.copyWith(fontSize: 9, color: Palette.textDim)),
                ),
              ),
            ),
            for (final b in ControlButton.values) _button(b, layout, size),
            // Toolbar.
            Positioned(
              top: 8,
              left: 0,
              right: 0,
              child: Center(child: _toolbar(layout)),
            ),
          ],
        );
      }),
    );
  }

  Widget _button(ControlButton b, ControlsLayout l, Size size) {
    final c = l.centerOf(b);
    final r = l.radiusOf(b);
    final sel = b == _selected;
    final color = _colors[b]!;
    return Positioned(
      left: c.dx - r,
      top: c.dy - r,
      width: r * 2,
      height: r * 2,
      child: GestureDetector(
        key: ValueKey('control-${b.name}'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _selected = b),
        onPanStart: (_) => setState(() => _selected = b),
        onPanUpdate: (d) => _move(b, l.centerOf(b) + d.delta, size),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: sel ? 0.35 : 0.18),
            border: Border.all(color: sel ? Palette.white : color, width: sel ? 3 : 2),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Text(_labels[b]!, style: const TextStyle(color: Palette.white, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolbar(ControlsLayout l) {
    final scale = _draft.of(_selected).scale;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: l.screen.width - 32 > 0 ? (l.screen.width - 32).clamp(0, 560) : 0),
      child: NeonPanel(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              const Expanded(child: Text('DRAG TO MOVE • PICK A CONTROL TO RESIZE', style: AppTheme.label, overflow: TextOverflow.ellipsis)),
              const Text('LEFT-HANDED', style: TextStyle(color: Palette.textDim, fontSize: 10, letterSpacing: 1)),
              Switch(
                key: const ValueKey('left-handed'),
                value: _draft.leftHanded,
                onChanged: (v) => setState(() {
                  _draft.leftHanded = v;
                  // Flipping starts from the mirrored defaults.
                  _draft.buttons.updateAll((_, p) => ButtonPlacement(scale: p.scale));
                }),
              ),
            ]),
            Row(children: [
              SizedBox(width: 70, child: Text(_labels[_selected]!, style: TextStyle(color: _colors[_selected], fontWeight: FontWeight.w900, fontSize: 11))),
              Expanded(
                child: Slider(
                  key: const ValueKey('size-slider'),
                  value: scale,
                  min: ControlsCustom.minScale,
                  max: ControlsCustom.maxScale,
                  onChanged: (v) => setState(() => _draft.buttons[_selected] = _draft.of(_selected).copyWith(scale: v)),
                ),
              ),
              SizedBox(width: 40, child: Text('${(scale * 100).round()}%', style: const TextStyle(color: Palette.white, fontSize: 11))),
            ]),
            Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
              NeonButton(label: 'RESET', dense: true, color: Palette.textDim, onTap: () => setState(_draft.reset)),
              NeonButton(label: 'CANCEL', dense: true, color: Palette.steel, onTap: () => Navigator.of(context).pop()),
              NeonButton(key: const ValueKey('save-controls'), label: 'SAVE', dense: true, color: Palette.toxin, onTap: _save),
            ]),
          ],
        ),
      ),
    );
  }
}
