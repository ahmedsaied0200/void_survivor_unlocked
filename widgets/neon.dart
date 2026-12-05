// Shared UI kit. (Class names kept from the first art pass; the style is
// now gritty military: dark worn-metal plates, flat buttons, no glow.)
import 'package:flutter/material.dart';

import '../core/theme/palette.dart';

/// Dark metal plate with a thin border and a coloured top edge.
class NeonPanel extends StatelessWidget {
  const NeonPanel({
    super.key,
    required this.child,
    this.color = Palette.accent,
    this.padding = const EdgeInsets.all(14),
    this.glow = false,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;

  /// Highlighted state: stronger border instead of a glow.
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Palette.panel,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: glow ? color.withValues(alpha: 0.8) : const Color(0x33A39C88), width: glow ? 1.5 : 1),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: color.withValues(alpha: 0.7), width: 2)),
        ),
        child: child,
      ),
    );
  }
}

/// Flat military button: dark fill, coloured left edge, press feedback.
class NeonButton extends StatefulWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = Palette.accent,
    this.icon,
    this.large = false,
    this.enabled = true,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Color color;
  final IconData? icon;
  final bool large;
  final bool enabled;
  final bool dense;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && widget.onTap != null;
    final c = enabled ? widget.color : Palette.textDim;
    final vPad = widget.large ? 15.0 : (widget.dense ? 7.0 : 11.0);
    final hPad = widget.large ? 30.0 : (widget.dense ? 12.0 : 18.0);
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              widget.onTap?.call();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 80),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
          decoration: BoxDecoration(
            color: _down ? const Color(0xFF2C2F31) : const Color(0xFF1E2022),
            border: Border(
              left: BorderSide(color: c, width: widget.large ? 5 : 3),
              top: const BorderSide(color: Color(0x22FFFFFF)),
              right: const BorderSide(color: Color(0x44000000)),
              bottom: const BorderSide(color: Color(0x66000000), width: 2),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: widget.large ? 22 : 16, color: c),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  color: enabled ? Palette.white : Palette.textDim,
                  fontSize: widget.large ? 18 : (widget.dense ? 11 : 13),
                  fontWeight: FontWeight.w800,
                  letterSpacing: widget.large ? 3 : 1.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin flat progress bar.
class NeonBar extends StatelessWidget {
  const NeonBar({super.key, required this.value, this.color = Palette.accent, this.height = 6});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Container(decoration: BoxDecoration(color: const Color(0xFF0A0B0C), border: Border.all(color: const Color(0x22FFFFFF), width: 0.5))),
          FractionallySizedBox(
            widthFactor: value.clamp(0, 1),
            child: Container(color: color),
          ),
        ],
      ),
    );
  }
}

class CoinLabel extends StatelessWidget {
  const CoinLabel(this.amount, {super.key, this.size = 16});
  final int amount;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size * 0.85,
          height: size * 0.85,
          decoration: BoxDecoration(
            color: Palette.coin,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF7A6220), width: 1.5),
          ),
        ),
        SizedBox(width: size * 0.35),
        Text(
          _format(amount),
          style: TextStyle(color: Palette.coin, fontSize: size, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }

  static String _format(int v) {
    final s = v.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}

/// Standard screen header with back button.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.trailing, this.onBack});
  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new, color: Palette.accent, size: 20),
          ),
          Container(width: 4, height: 22, color: Palette.blood),
          const SizedBox(width: 10),
          Text(title, style: const TextStyle(color: Palette.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 4)),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Scrap (camp currency) amount with a small gear-plate icon.
class ScrapLabel extends StatelessWidget {
  const ScrapLabel(this.amount, {super.key, this.size = 16});
  final int amount;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.settings, size: size, color: Palette.steel),
        SizedBox(width: size * 0.25),
        Text('$amount', style: TextStyle(color: const Color(0xFFB8C4CC), fontSize: size, fontWeight: FontWeight.w900)),
      ],
    );
  }
}
