import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';
import '../../services/game_services.dart';
import '../../widgets/emblem_painter.dart';
import '../../widgets/game_logo.dart';
import '../main_menu/main_menu_screen.dart';

/// Animated intro shown right after the native splash while the save file
/// and audio load. It continues the native splash seamlessly (same colour,
/// same emblem), then fades into the main menu.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.servicesFuture, required this.onReady});

  final Future<GameServices> servicesFuture;
  final ValueChanged<GameServices> onReady;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const _minDuration = Duration(milliseconds: 2200);

  late final AnimationController _c = AnimationController(vsync: this, duration: _minDuration)..forward();
  Object? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      // Wait for loading and the minimum splash time together.
      final (services, _) = await (widget.servicesFuture, Future<void>.delayed(_minDuration)).wait;
      if (!mounted) return;
      widget.onReady(services);
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        pageBuilder: (_, _, _) => MainMenuScreen(services: services),
        transitionDuration: const Duration(milliseconds: 600),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ));
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EmblemPainter.background,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          return LayoutBuilder(builder: (context, box) {
            final short = math.min(box.maxWidth, box.maxHeight);
            final emblem = short * 0.42;
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _IntroPainter(t)),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: emblem,
                        height: emblem,
                        child: CustomPaint(painter: _EmblemPainter(t)),
                      ),
                      SizedBox(height: short * 0.04),
                      Opacity(
                        opacity: Curves.easeOut.transform(((t - 0.45) / 0.3).clamp(0.0, 1.0)),
                        child: Transform.translate(
                          offset: Offset(0, (1 - ((t - 0.45) / 0.3).clamp(0.0, 1.0)) * 12),
                          child: GameLogo(size: (short * 0.09).clamp(26.0, 54.0), centered: true),
                        ),
                      ),
                      SizedBox(height: short * 0.05),
                      SizedBox(
                        width: short * 0.5,
                        child: _error != null
                            ? Text('Failed to load: $_error', textAlign: TextAlign.center, style: const TextStyle(color: Palette.red, fontSize: 12))
                            : _LoadingBar(progress: t),
                      ),
                    ],
                  ),
                ),
              ],
            );
          });
        },
      ),
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final a = ((progress - 0.6) / 0.2).clamp(0.0, 1.0);
    return Opacity(
      opacity: a,
      child: Column(
        children: [
          Container(
            height: 3,
            color: const Color(0xFF2A2522),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(widthFactor: Curves.easeInOut.transform(progress), child: Container(color: Palette.blood)),
          ),
          const SizedBox(height: 8),
          const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('ENTERING THE INFECTED ZONE',
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.textDim, fontSize: 10, letterSpacing: 3, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

/// Emblem zooms in from the native splash size, the crosshair "locks on"
/// with a quick rotation and a recoil-like pulse.
class _EmblemPainter extends CustomPainter {
  _EmblemPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final appear = Curves.easeOutBack.transform((t / 0.35).clamp(0.0, 1.0));
    final lock = ((t - 0.3) / 0.15).clamp(0.0, 1.0);
    final pulse = lock > 0 && lock < 1 ? math.sin(lock * math.pi) * 0.05 : 0.0;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate((1 - Curves.easeOut.transform(lock)) * 0.35);
    canvas.scale(0.75 + 0.25 * appear + pulse);
    EmblemPainter.paintEmblem(canvas, Offset.zero, s * 0.46);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EmblemPainter old) => old.t != t;
}

/// Background: dust drifting through a slow light sweep, plus a dark-red
/// flash when the crosshair locks on.
class _IntroPainter extends CustomPainter {
  _IntroPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final lockFlash = math.max(0.0, 1 - ((t - 0.42).abs() / 0.08));
    if (lockFlash > 0) {
      canvas.drawRect(rect, Paint()..color = Palette.bloodDark.withValues(alpha: 0.35 * lockFlash));
    }
    final rnd = math.Random(4);
    final p = Paint();
    for (var i = 0; i < 60; i++) {
      final x = (rnd.nextDouble() + t * (0.02 + rnd.nextDouble() * 0.04)) % 1.0;
      final y = (rnd.nextDouble() - t * 0.05) % 1.0;
      p.color = const Color(0xFF9A948A).withValues(alpha: 0.12 + rnd.nextDouble() * 0.2);
      canvas.drawCircle(Offset(x * size.width, y * size.height), 0.6 + rnd.nextDouble() * 1.4, p);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0x00000000), Color(0xB0000000)],
          stops: const [0.5, 1],
        ).createShader(Rect.fromCircle(center: rect.center, radius: size.longestSide * 0.7)),
    );
  }

  @override
  bool shouldRepaint(covariant _IntroPainter old) => old.t != t;
}
