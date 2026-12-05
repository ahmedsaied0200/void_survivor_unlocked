import 'package:flutter/material.dart';

import '../core/config/tips_config.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/palette.dart';

/// One tip or story line in a quiet panel. Picks a new one each time it is
/// created.
class TipCard extends StatefulWidget {
  const TipCard({super.key, this.maxWidth = 520});
  final double maxWidth;

  @override
  State<TipCard> createState() => _TipCardState();
}

class _TipCardState extends State<TipCard> {
  late final (String, String) _tip = TipsConfig.pick();

  @override
  Widget build(BuildContext context) {
    final lore = _tip.$1 != 'TIP';
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: widget.maxWidth),
      child: Container(
        key: const ValueKey('tip-card'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xCC151718),
          border: Border(left: BorderSide(color: lore ? Palette.red : Palette.accent, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_tip.$1, style: AppTheme.label.copyWith(color: lore ? Palette.red : Palette.accent, fontSize: 9)),
            const SizedBox(height: 4),
            Text(_tip.$2, style: TextStyle(color: Palette.white, fontSize: 12, height: 1.35, fontStyle: lore ? FontStyle.italic : FontStyle.normal)),
          ],
        ),
      ),
    );
  }
}

/// Shown while a run loads: a pulsing label and a tip.
class LoadingTipScreen extends StatelessWidget {
  const LoadingTipScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Palette.void0,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5, color: Palette.accent)),
          SizedBox(height: 14),
          Text('DEPLOYING...', style: TextStyle(color: Palette.textDim, letterSpacing: 6, fontWeight: FontWeight.w800)),
          SizedBox(height: 18),
          TipCard(),
        ],
      ),
    );
  }
}
