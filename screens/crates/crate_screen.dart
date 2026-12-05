import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/config/side_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/palette.dart';
import '../../services/crate_service.dart';
import '../../services/game_services.dart';
import '../../widgets/neon.dart';
import '../../widgets/void_background.dart';

/// Opens supply crates with keys found in play: the crate shakes, bursts
/// and shows what was inside.
class CrateScreen extends StatefulWidget {
  const CrateScreen({super.key, required this.services, this.random});
  final GameServices services;

  /// Tests pass a seeded random.
  final math.Random? random;

  @override
  State<CrateScreen> createState() => _CrateScreenState();
}

class _CrateScreenState extends State<CrateScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final math.Random _rnd = widget.random ?? math.Random();
  CrateReward? _reward;
  bool _opening = false;

  GameServices get s => widget.services;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening || s.profile.keys <= 0) return;
    setState(() {
      _opening = true;
      _reward = null;
    });
    s.audio.click();
    await _anim.forward(from: 0);
    final r = s.crates.open(s.profile, _rnd);
    s.commit();
    if (r != null) {
      r.rare ? s.audio.achievement() : s.audio.purchase();
      s.haptics.medium();
    }
    if (mounted) {
      setState(() {
        _opening = false;
        _reward = r;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys = s.profile.keys;
    return Scaffold(
      body: VoidBackground(
        child: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: 'SUPPLY CRATES',
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.vpn_key, color: Palette.coin, size: 18),
                  const SizedBox(width: 4),
                  Text('$keys', key: const ValueKey('key-count'), style: const TextStyle(color: Palette.coin, fontWeight: FontWeight.w900, fontSize: 16)),
                ]),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final crate = (math.min(box.maxWidth, box.maxHeight) * 0.42).clamp(90.0, 220.0);
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        SizedBox(
                          width: crate * 1.6,
                          height: crate,
                          child: AnimatedBuilder(
                            animation: _anim,
                            builder: (context, _) => CustomPaint(painter: _CratePainter(_anim.value, open: _reward != null && !_opening)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (_reward != null) _rewardCard(_reward!),
                        const SizedBox(height: 12),
                        NeonButton(
                          key: const ValueKey('open-crate'),
                          label: keys > 0 ? (_reward == null ? 'OPEN CRATE' : 'OPEN ANOTHER') : 'NO KEYS',
                          icon: Icons.vpn_key,
                          large: true,
                          color: keys > 0 ? Palette.coin : Palette.textDim,
                          enabled: keys > 0 && !_opening,
                          onTap: _open,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Keys drop from bosses (${(KeyConfig.bossChance * 100).round()}%), the daily dungeon (${KeyConfig.dungeonKeys}), '
                          'the weekly mission chain (${KeyConfig.chainKeys}), supply drops and now and then from elites.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Palette.textDim, fontSize: 11),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rewardCard(CrateReward r) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: NeonPanel(
          key: const ValueKey('crate-reward'),
          color: r.color,
          glow: r.rare,
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            if (r.rare) Text('RARE FIND', style: AppTheme.label.copyWith(color: Palette.coin, letterSpacing: 4)),
            Text(r.title, textAlign: TextAlign.center, style: TextStyle(color: r.color, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2)),
            const SizedBox(height: 4),
            Text(r.detail, textAlign: TextAlign.center, style: const TextStyle(color: Palette.textDim, fontSize: 12)),
          ]),
        ),
      );
}

/// A military crate that shakes harder and harder, then bursts open.
class _CratePainter extends CustomPainter {
  _CratePainter(this.t, {required this.open});
  final double t;
  final bool open;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cw = h * 1.1, ch = h * 0.62;
    final shake = t < 0.85 ? math.sin(t * 90) * t * 7 : 0.0;
    canvas.save();
    canvas.translate(w / 2 + shake, h * 0.92);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: cw * 1.25, height: ch * 0.25), Paint()..color = const Color(0x66000000));
    final body = Rect.fromLTWH(-cw / 2, -ch, cw, ch);
    canvas.drawRect(body, Paint()..color = const Color(0xFF4E5A34));
    for (var i = 1; i < 4; i++) {
      final x = body.left + body.width * i / 4;
      canvas.drawLine(Offset(x, body.top), Offset(x, body.bottom), Paint()
        ..color = const Color(0xFF3A4426)
        ..strokeWidth = 2);
    }
    canvas.drawRect(Rect.fromLTWH(body.left, body.top + ch * 0.42, cw, ch * 0.14), Paint()..color = const Color(0xFF2E3420));
    // Stencil star.
    canvas.drawCircle(Offset(0, body.top + ch * 0.5), ch * 0.12, Paint()..color = const Color(0x66E8E2D4));
    // Lid: lifts off when open.
    final lift = open ? ch * 0.55 : (t > 0.85 ? (t - 0.85) / 0.15 * ch * 0.4 : 0.0);
    final lid = Rect.fromLTWH(-cw / 2 - 6, -ch - ch * 0.2 - lift, cw + 12, ch * 0.2);
    canvas.save();
    if (open) canvas.rotate(-0.25);
    canvas.drawRect(lid, Paint()..color = const Color(0xFF5E6A3E));
    canvas.restore();
    // Glow when the lid comes off.
    final glow = open ? 1.0 : (t > 0.8 ? (t - 0.8) / 0.2 : 0.0);
    if (glow > 0) {
      canvas.drawCircle(Offset(0, body.top), ch * 0.7 * glow, Paint()
        ..color = Color.fromRGBO(232, 210, 122, 0.35 * glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CratePainter old) => old.t != t || old.open != open;
}
