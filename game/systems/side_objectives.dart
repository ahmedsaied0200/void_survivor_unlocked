import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/config/game_config.dart';
import '../../core/config/pickup_config.dart';
import '../../core/config/side_config.dart';
import '../../core/theme/palette.dart';
import '../../models/statistics_model.dart';
import '../game_events.dart';
import '../void_survivor_game.dart';

/// One live side objective.
class SideObjective {
  SideObjective(this.kind, this.position, this.timeLeft);
  final SideKind kind;
  final Vector2 position;
  double timeLeft;

  /// Seconds spent in the radio zone.
  double held = 0;
  bool inZone = false;

  double get total => kind == SideKind.supplyDrop ? SideConfig.supplyTime : SideConfig.radioTime;
  double get progress => kind == SideKind.radio ? (held / SideConfig.radioHold).clamp(0.0, 1.0) : 0;
}

/// Pops up an optional goal during some waves: grab a supply drop or hold a
/// radio. Done in time it pays out; ignored, it simply goes away.
class SideObjectiveSystem extends Component with HasGameReference<VoidSurvivorGame> {
  SideObjectiveSystem() : super(priority: 6);

  final math.Random _rnd = math.Random();
  SideObjective? active;

  /// Waiting to appear this wave (seconds), or null.
  double? _pending;
  SideKind _pendingKind = SideKind.supplyDrop;

  /// Completed / failed so far (for tests and stats).
  int completed = 0;
  int failed = 0;
  double _t = 0;

  bool get _allowed => !game.setup.hasObjective && !game.setup.isBossRush;

  @override
  void onMount() {
    super.onMount();
    game.events.listen(_onEvent);
  }

  @override
  void onRemove() {
    game.events.unlisten(_onEvent);
    super.onRemove();
  }

  void _onEvent(GameEvent e) {
    if (e is! WaveStartedEvent || e.isBossWave || !_allowed || active != null) return;
    if (e.wave < SideConfig.fromWave || _rnd.nextDouble() >= SideConfig.chance) return;
    schedule(_rnd.nextBool() ? SideKind.supplyDrop : SideKind.radio,
        delay: SideConfig.delayMin + _rnd.nextDouble() * (SideConfig.delayMax - SideConfig.delayMin));
  }

  /// Queues an objective to appear after [delay] seconds.
  void schedule(SideKind kind, {double delay = 0}) {
    _pendingKind = kind;
    _pending = delay;
  }

  void _spawn(SideKind kind) {
    final p = game.player.position;
    final pos = Vector2.zero();
    for (var tries = 0; tries < 12; tries++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final d = SideConfig.distMin + _rnd.nextDouble() * (SideConfig.distMax - SideConfig.distMin);
      pos.setValues(
        (p.x + math.cos(a) * d).clamp(150.0, WorldConfig.width - 150),
        (p.y + math.sin(a) * d).clamp(150.0, WorldConfig.height - 150),
      );
      if (!(game.obstacles?.overlaps(pos.x, pos.y, 50) ?? false)) break;
    }
    game.obstacles?.pushOut(pos, 40);
    final o = SideObjective(kind, pos, kind == SideKind.supplyDrop ? SideConfig.supplyTime : SideConfig.radioTime);
    active = o;
    game.hud.toast(SideConfig.title(kind), kind == SideKind.supplyDrop ? 'Reach the crate before it is gone' : 'Hold the radio to call for supplies',
        Palette.coin);
    game.audio.waveStart();
  }

  @override
  void update(double dt) {
    _t += dt;
    if (game.isRunOver) return;
    final pending = _pending;
    if (pending != null) {
      _pending = pending - dt;
      if (_pending! <= 0) {
        _pending = null;
        if (active == null) _spawn(_pendingKind);
      }
    }
    final o = active;
    if (o == null) return;
    o.timeLeft -= dt;
    final d = game.player.position.distanceTo(o.position);
    switch (o.kind) {
      case SideKind.supplyDrop:
        if (d <= SideConfig.supplyReach) {
          _complete(o);
          return;
        }
      case SideKind.radio:
        o.inZone = d <= SideConfig.radioRadius;
        if (o.inZone) o.held += dt;
        if (o.held >= SideConfig.radioHold) {
          _complete(o);
          return;
        }
    }
    if (o.timeLeft <= 0) {
      failed++;
      active = null;
      game.hud.flashMessage('${SideConfig.title(o.kind)} LOST', color: Palette.textDim);
    }
  }

  void _complete(SideObjective o) {
    completed++;
    active = null;
    final wave = math.max(1, game.waves.wave);
    final at = o.position.clone();
    switch (o.kind) {
      case SideKind.supplyDrop:
        game.grantRewards(SideConfig.supplyCoins(wave), 20 + wave * 3, at: at);
        // The crate bursts open with supplies.
        game.pickups.spawn(PickupKind.ammo, at.x - 24, at.y + 10);
        game.pickups.spawn(game.mods.healingEnabled ? PickupKind.medkit : PickupKind.haste, at.x + 24, at.y + 10);
        game.pickups.spawn(PickupKind.doubleDamage, at.x, at.y - 22);
        if (_rnd.nextDouble() < SideConfig.supplyKeyChance) game.grantKey(at: at);
      case SideKind.radio:
        game.grantRewards(SideConfig.radioCoins(wave), SideConfig.radioXp(wave), at: at);
        game.grantScrap(SideConfig.radioScrap, at: at);
    }
    game.runStats.delta.addCounter(StatKeys.sideObjectives);
    game.effects.ring(at.x, at.y, 120, Palette.coin, life: 0.6);
    game.hud.toast('${SideConfig.title(o.kind)} COMPLETE', 'Supplies secured', Palette.toxin);
    game.audio.waveComplete();
  }

  // ----------------------------------------------------------- drawing

  final Paint _fill = Paint();
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  @override
  void render(Canvas canvas) {
    final o = active;
    if (o == null) return;
    final x = o.position.x, y = o.position.y;
    final pulse = 0.5 + 0.5 * math.sin(_t * 5);
    switch (o.kind) {
      case SideKind.supplyDrop:
        // Smoke flare and a parachuted crate.
        _fill.color = const Color(0x55D4AE45);
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 90 + pulse * 12, height: 34 + pulse * 5), _fill);
        _fill.color = const Color(0xFF6E5A3A);
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y - 14), width: 34, height: 26), _fill);
        _fill.color = const Color(0xFF4E3E26);
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y - 14), width: 34, height: 4), _fill);
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y - 14), width: 4, height: 26), _fill);
        for (var i = 0; i < 3; i++) {
          final t = (_t * 0.6 + i / 3) % 1;
          _fill.color = Color.fromRGBO(212, 174, 69, 0.35 * (1 - t));
          canvas.drawCircle(Offset(x + 14 + t * 10, y - 30 - t * 70), 8 + t * 14, _fill);
        }
      case SideKind.radio:
        const r = SideConfig.radioRadius;
        final rect = Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 2 * 0.62);
        _fill.color = (o.inZone ? Palette.toxin : Palette.coin).withValues(alpha: 0.1);
        canvas.drawOval(rect, _fill);
        _ring.color = (o.inZone ? Palette.toxin : Palette.coin).withValues(alpha: 0.5 + 0.3 * pulse);
        canvas.drawOval(rect, _ring);
        _ring.color = Palette.toxin;
        canvas.drawArc(rect.inflate(6), -math.pi / 2, math.pi * 2 * o.progress, false, _ring);
        // Transmitter.
        _fill.color = const Color(0xFF3A3E38);
        canvas.drawRect(Rect.fromCenter(center: Offset(x, y - 12), width: 26, height: 20), _fill);
        _ring
          ..color = const Color(0xFF8A8E88)
          ..strokeWidth = 2;
        canvas.drawLine(Offset(x + 8, y - 22), Offset(x + 14, y - 58), _ring);
        _ring.strokeWidth = 3;
        _fill.color = pulse > 0.5 ? const Color(0xFFE04A3A) : const Color(0xFF5A1E18);
        canvas.drawCircle(Offset(x + 14, y - 60), 3.5, _fill);
    }
  }
}
