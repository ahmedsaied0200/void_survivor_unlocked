part of 'main_menu_screen.dart';

/// Big pulsing start button, labelled with the selected game mode.
class _StartButton extends StatefulWidget {
  const _StartButton({required this.onTap, required this.label, this.compact = false});
  final VoidCallback onTap;
  final String label;
  final bool compact;

  @override
  State<_StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<_StartButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  bool _down = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: widget.compact ? 12 : 18),
            // Painted-steel slab in dried-blood red; a slow brightness
            // "breath" replaces the old neon pulse.
            decoration: BoxDecoration(
              color: Color.lerp(const Color(0xFF7E1A15), const Color(0xFF9A231C), _c.value),
              border: const Border(
                top: BorderSide(color: Color(0x33FFFFFF)),
                bottom: BorderSide(color: Color(0xAA000000), width: 4),
              ),
              boxShadow: const [BoxShadow(color: Color(0xAA000000), blurRadius: 12, offset: Offset(0, 6))],
            ),
            child: child,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.play_arrow_rounded, size: 30, color: Palette.white),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(widget.label, maxLines: 1, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 6)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
