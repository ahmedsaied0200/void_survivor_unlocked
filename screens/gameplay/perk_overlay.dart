import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/config/perk_config.dart';
import '../../core/theme/palette.dart';

IconData perkIcon(PerkGlyph g) => switch (g) {
  PerkGlyph.damage => Icons.gps_fixed,
  PerkGlyph.fireRate => Icons.bolt,
  PerkGlyph.reload => Icons.autorenew,
  PerkGlyph.magazine => Icons.view_week,
  PerkGlyph.pierce => Icons.double_arrow,
  PerkGlyph.crit => Icons.center_focus_strong,
  PerkGlyph.speed => Icons.directions_run,
  PerkGlyph.health => Icons.favorite,
  PerkGlyph.armor => Icons.shield,
  PerkGlyph.regen => Icons.healing,
  PerkGlyph.leech => Icons.water_drop,
  PerkGlyph.heal => Icons.medical_services,
  PerkGlyph.coins => Icons.paid,
  PerkGlyph.grenade => Icons.brightness_high,
  PerkGlyph.magnet => Icons.open_with,
  PerkGlyph.skull => Icons.whatshot,
};

/// Shown after every cleared wave: pick one of three run-only upgrades.
/// A random card is taken when the timer runs out.
///
/// Takes plain data instead of the game so it can be laid out and tested
/// on its own.
class PerkOverlay extends StatefulWidget {
  const PerkOverlay({super.key, required this.wave, required this.choices, required this.stacksOf, required this.onPick});

  final int wave;
  final List<PerkId> choices;

  /// How many times a perk has already been taken this run.
  final int Function(PerkId id) stacksOf;
  final ValueChanged<PerkId> onPick;

  @override
  State<PerkOverlay> createState() => _PerkOverlayState();
}

class _PerkOverlayState extends State<PerkOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _timer =
      AnimationController(
          vsync: this,
          duration: Duration(milliseconds: (PerkConfig.pickSeconds * 1000).round()),
        )
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _autoPick();
        })
        ..forward();

  late final List<PerkId> _choices = List.of(widget.choices);
  bool _done = false;

  void _autoPick() {
    if (_done || _choices.isEmpty) return;
    _pick(_choices[math.Random().nextInt(_choices.length)]);
  }

  void _pick(PerkId id) {
    if (_done) return;
    _done = true;
    widget.onPick(id);
  }

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Palette.void0.withValues(alpha: 0.86),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxHeight < 380;
            final cardW = math.min(230.0, (box.maxWidth - 64) / math.max(1, _choices.length) - 12);
            // Scrolls instead of overflowing on very short screens.
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'WAVE ${widget.wave} CLEARED',
                      style: const TextStyle(color: Palette.textDim, fontSize: 11, letterSpacing: 4, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'CHOOSE AN UPGRADE',
                      style: TextStyle(fontSize: compact ? 18 : 24, fontWeight: FontWeight.w900, letterSpacing: 5, color: Palette.white),
                    ),
                    SizedBox(height: compact ? 10 : 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < _choices.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: _PerkCard(
                              def: PerkConfig.of(_choices[i]),
                              stacks: widget.stacksOf(_choices[i]),
                              width: cardW,
                              compact: compact,
                              hotkey: i + 1,
                              onTap: () => _pick(_choices[i]),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: compact ? 10 : 18),
                    SizedBox(
                      width: math.min(360.0, box.maxWidth * 0.6),
                      child: AnimatedBuilder(
                        animation: _timer,
                        builder: (context, _) {
                          final left = (PerkConfig.pickSeconds * (1 - _timer.value)).ceil();
                          return Column(
                            children: [
                              Container(
                                height: 4,
                                color: const Color(0xFF2A2522),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: 1 - _timer.value,
                                  child: Container(color: left <= 3 ? Palette.red : Palette.accent),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'AUTO PICK IN $left',
                                style: TextStyle(
                                  color: left <= 3 ? Palette.red : Palette.textDim,
                                  fontSize: 10,
                                  letterSpacing: 3,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PerkCard extends StatefulWidget {
  const _PerkCard({
    required this.def,
    required this.stacks,
    required this.width,
    required this.compact,
    required this.hotkey,
    required this.onTap,
  });

  final PerkDef def;
  final int stacks;
  final double width;
  final bool compact;
  final int hotkey;
  final VoidCallback onTap;

  @override
  State<_PerkCard> createState() => _PerkCardState();
}

class _PerkCardState extends State<_PerkCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.def;
    final compact = widget.compact;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 80),
        child: Container(
          width: widget.width,
          padding: EdgeInsets.all(compact ? 10 : 14),
          decoration: BoxDecoration(
            color: Palette.panel,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: d.color.withValues(alpha: _down ? 1 : 0.55), width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 12, offset: Offset(0, 5))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: compact ? 40 : 54,
                height: compact ? 40 : 54,
                decoration: BoxDecoration(
                  color: d.color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(color: d.color.withValues(alpha: 0.7)),
                ),
                child: Icon(perkIcon(d.glyph), color: d.color, size: compact ? 22 : 28),
              ),
              SizedBox(height: compact ? 6 : 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  d.name,
                  maxLines: 1,
                  style: TextStyle(color: d.color, fontSize: compact ? 13 : 15, fontWeight: FontWeight.w900, letterSpacing: 2),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: compact ? 42 : 50,
                child: Text(
                  d.description,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Palette.white, fontSize: compact ? 11 : 12.5, height: 1.25),
                ),
              ),
              const SizedBox(height: 8),
              if (d.maxStacks > 0)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < d.maxStacks; i++)
                      Container(
                        width: 12,
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        color: i < widget.stacks
                            ? d.color
                            : (i == widget.stacks ? d.color.withValues(alpha: 0.45) : const Color(0xFF3A3531)),
                      ),
                  ],
                )
              else
                const Text('INSTANT', style: TextStyle(color: Palette.textDim, fontSize: 9, letterSpacing: 2)),
            ],
          ),
        ),
      ),
    );
  }
}
