import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextStyle, FontWeight, Shadow, TextAlign;

import '../../core/config/ammo_config.dart';
import '../../core/config/mode_config.dart';
import '../../core/config/pickup_config.dart';
import '../../core/config/story_config.dart';
import '../../core/config/side_config.dart';
import '../../core/config/view_config.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/cached_text.dart';
import '../systems/pickup_system.dart';
import '../systems/wave_events.dart';
import '../systems/wave_manager.dart';
import '../void_survivor_game.dart';

class _Toast {
  _Toast(this.title, this.body, this.color, this.sub);
  final String title, body;
  final String? sub;
  final Color color;
  double t = 0;
  final CachedText titleText = CachedText(const TextStyle());
  final CachedText bodyText = CachedText(const TextStyle());
  final CachedText subText = CachedText(const TextStyle());
}

class _Feed {
  _Feed(this.text, this.color);
  final String text;
  final Color color;
  double t = 0;
  final CachedText painter = CachedText(const TextStyle());
}

/// Heads-up display drawn in screen space. Reads game state each frame and
/// only re-lays out text when values change.
class Hud extends Component with HasGameReference<VoidSurvivorGame> {
  Hud() : super(priority: 5);

  static const _shadow = [Shadow(color: Color(0xCC000000), blurRadius: 4)];
  static TextStyle _style(double size, Color c, {FontWeight w = FontWeight.w800, double spacing = 1}) =>
      TextStyle(color: c, fontSize: size, fontWeight: w, letterSpacing: spacing, shadows: _shadow);

  final Paint _fill = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;
  final Paint _vignette = Paint();

  late final CachedText _wave = CachedText(_style(16, Palette.white, w: FontWeight.w900, spacing: 2));
  late final CachedText _remaining = CachedText(_style(10, Palette.textDim));
  late final CachedText _hp = CachedText(_style(11, Palette.white));
  late final CachedText _shield = CachedText(_style(10, Palette.shield));
  late final CachedText _coins = CachedText(_style(14, Palette.coin, w: FontWeight.w900), align: TextAlign.right);
  late final CachedText _kills = CachedText(_style(10, Palette.textDim), align: TextAlign.right);
  late final CachedText _level = CachedText(_style(10, Palette.xp, w: FontWeight.w900));
  late final CachedText _ammo = CachedText(_style(20, Palette.white, w: FontWeight.w900));
  late final CachedText _weaponName = CachedText(_style(10, Palette.accent, spacing: 2));
  late final CachedText _mag = CachedText(_style(11, Palette.textDim));
  late final CachedText _bossName = CachedText(_style(13, Palette.white, w: FontWeight.w900, spacing: 3));
  late final CachedText _bossPhase = CachedText(_style(10, Palette.textDim, spacing: 2));

  // Banner.
  late final CachedText _bannerTitle = CachedText(_style(40, Palette.white, w: FontWeight.w900, spacing: 6));
  late final CachedText _bannerSub = CachedText(_style(14, Palette.accent, spacing: 3));
  double _bannerT = -1;
  double _bannerDuration = 2.2;
  Color _bannerColor = Palette.accent;

  // Flash message.
  late final CachedText _flash = CachedText(_style(16, Palette.white, w: FontWeight.w900, spacing: 3));
  double _flashT = -1;

  // Level up.
  late final CachedText _levelUp = CachedText(_style(28, Palette.xp, w: FontWeight.w900, spacing: 5));
  double _levelUpT = -1;

  final List<_Toast> _toasts = [];
  final List<_Feed> _feed = [];

  // Kill streak + active power-ups.
  late final CachedText _streak = CachedText(_style(15, Palette.amber, w: FontWeight.w900, spacing: 2));
  late final CachedText _streakSub = CachedText(_style(9, Palette.textDim, spacing: 1));
  late final List<CachedText> _buffs = List.generate(3, (_) => CachedText(_style(10, Palette.white, spacing: 1)));

  final Paint _fogPaint = Paint();
  double _fogStrength = -1;
  final Paint _darkPaint = Paint();

  Object? _styledBoss;
  Object? _styledWeapon;
  double _damageFlash = 0;
  double _xpPulse = 0;
  double _time = 0;

  // ------------------------------------------------------------- API

  void waveBanner(String title, String sub) {
    _bannerTitle
      ..style = _style(40, Palette.white, w: FontWeight.w900, spacing: 6)
      ..set(title);
    _bannerSub
      ..style = _style(13, Palette.accent, spacing: 3)
      ..set(sub);
    _bannerColor = Palette.accent;
    _bannerT = 0;
    _bannerDuration = 2.2;
  }

  void waveComplete(int wave, int coins, int xp) {
    _bannerTitle
      ..style = _style(30, Palette.toxin, w: FontWeight.w900, spacing: 5)
      ..set('WAVE $wave CLEARED');
    _bannerSub
      ..style = _style(13, Palette.coin, spacing: 2)
      ..set('+$coins COINS   +$xp XP');
    _bannerColor = Palette.toxin;
    _bannerT = 0;
    _bannerDuration = 2.4;
  }

  void bossIntro(String name, String title, int cycle, Color accent) {
    _bannerTitle
      ..style = _style(38, accent, w: FontWeight.w900, spacing: 6)
      ..set(name);
    final empowered = cycle > 0 ? '   •   EMPOWERED x${cycle + 1}' : '';
    _bannerSub
      ..style = _style(13, Palette.white, spacing: 3)
      ..set('${title.toUpperCase()}$empowered');
    _bannerColor = accent;
    _bannerT = 0;
    _bannerDuration = 2.8;
  }

  void flashMessage(String text, {Color color = Palette.white}) {
    _flash
      ..style = _style(16, color, w: FontWeight.w900, spacing: 3)
      ..set(text);
    _flashT = 0;
  }

  void showWeaponName(String name, Color color) => flashMessage(name, color: color);

  void levelUp(int level) {
    _levelUp.set('LEVEL $level');
    _levelUpT = 0;
    game.effects.sparkle(game.player.position.x, game.player.position.y, Palette.xp, amount: 24, force: 220);
    game.effects.ring(game.player.position.x, game.player.position.y, 140, Palette.xp, life: 0.6);
  }

  void toast(String title, String body, Color color, {String? sub}) {
    final t = _Toast(title, body, color, sub);
    t.titleText
      ..style = _style(9, color, spacing: 2)
      ..set(title);
    t.bodyText
      ..style = _style(13, Palette.white, w: FontWeight.w900)
      ..set(body);
    if (sub != null) {
      t.subText
        ..style = _style(9, Palette.coin)
        ..set(sub);
    }
    _toasts.add(t);
    if (_toasts.length > 3) _toasts.removeAt(0);
  }

  void killFeed(String text, Color color) {
    final f = _Feed(text, color);
    f.painter
      ..style = _style(10, color, spacing: 1.5)
      ..set(text);
    _feed.insert(0, f);
    if (_feed.length > 4) _feed.removeLast();
  }

  void damageFlash(double fraction) => _damageFlash = math.min(1, _damageFlash + 0.35 + fraction * 2);
  void pulseXp() => _xpPulse = 1;

  // ------------------------------------------------------------ loop

  @override
  void update(double dt) {
    _time += dt;
    if (_bannerT >= 0) {
      _bannerT += dt;
      if (_bannerT > _bannerDuration) _bannerT = -1;
    }
    if (_flashT >= 0) {
      _flashT += dt;
      if (_flashT > 1.6) _flashT = -1;
    }
    if (_levelUpT >= 0) {
      _levelUpT += dt;
      if (_levelUpT > 2) _levelUpT = -1;
    }
    for (final t in _toasts) {
      t.t += dt;
    }
    _toasts.removeWhere((t) => t.t > 3.2);
    for (final f in _feed) {
      f.t += dt;
    }
    _feed.removeWhere((f) => f.t > 3);
    _damageFlash = math.max(0, _damageFlash - dt * 2.2);
    _xpPulse = math.max(0, _xpPulse - dt * 3);
  }

  @override
  void render(Canvas canvas) {
    final l = game.touch.layout;
    final w = l.screen.width, h = l.screen.height;
    final u = l.unit;
    final pad = l.safePad;

    _renderNight(canvas, w, h);
    _renderDarkness(canvas, w, h);
    _renderVignette(canvas, w, h);

    // ---------------------------------------------------- top-left panel
    final p = game.player;
    final panelW = 190 * u;
    var y = pad;
    _wave.set(game.waves.wave == 0 ? 'GET READY' : (game.isNight ? 'NIGHT ${game.waves.wave}' : 'WAVE ${game.waves.wave}'));
    _wave.paint(canvas, Offset(pad, y));
    final wm = game.waves;
    if (wm.phase == WavePhase.active) {
      _remaining.set('${wm.remaining} INFECTED REMAINING');
      _remaining.paint(canvas, Offset(pad + _wave.size.width + 10 * u, y + 5 * u));
    }
    y += _wave.size.height + 4 * u;

    // Health bar.
    final hpFrac = p.healthFraction;
    final barH = 12 * u;
    _bar(canvas, Rect.fromLTWH(pad, y, panelW, barH), hpFrac,
        hpFrac < 0.3 ? Color.lerp(Palette.red, Palette.amber, 0.5 + 0.5 * math.sin(_time * 10))! : Palette.health);
    _hp.set('${p.health.ceil()} / ${p.stats.maxHealth.round()}');
    _hp.paint(canvas, Offset(pad + 6 * u, y + barH / 2), ay: 0.5);
    y += barH + 4 * u;

    // Shield bar.
    if (p.shieldMax > 0) {
      final sf = p.shieldMax > 0 ? p.shield / p.shieldMax : 0.0;
      _bar(canvas, Rect.fromLTWH(pad, y, panelW * 0.75, 6 * u), sf, Palette.shield);
      _shield.set(p.shield > 0 ? 'SHIELD ${p.shield.ceil()}' : 'SHIELD BROKEN');
      _shield.paint(canvas, Offset(pad + panelW * 0.75 + 6 * u, y + 3 * u), ay: 0.5);
      y += 10 * u;
    }

    // XP bar with level.
    final prof = game.services.profile;
    final xpFrac = game.services.progression.levelProgress(prof);
    _level.set('LV ${prof.level}');
    _level.paint(canvas, Offset(pad, y + 2 * u));
    final xpX = pad + _level.size.width + 6 * u;
    _bar(canvas, Rect.fromLTWH(xpX, y + 4 * u, panelW - (xpX - pad), 4 * u), xpFrac,
        Color.lerp(Palette.xp, Palette.white, _xpPulse * 0.6)!);
    final sideY = _renderSide(canvas, pad, y + 18 * u, u, w, h);
    final storyY = _renderStory(canvas, pad, sideY, u, w, h);
    final statusY = _renderEscort(canvas, pad, storyY, u, w, h);
    _renderStatus(canvas, pad, statusY, u);

    // ---------------------------------------------------- top-right
    final rightX = l.pauseCenter.dx - l.pauseRadius - 12 * u;
    _coins.set('${game.runStats.coinsEarned}');
    final coinY = pad + 2 * u;
    _coins.paint(canvas, Offset(rightX, coinY), ax: 1);
    _drawCoin(canvas, Offset(rightX - _coins.size.width - 10 * u, coinY + _coins.size.height / 2), 6 * u);
    _kills.set('${game.runStats.normalKills + game.runStats.hybridKills} KILLS');
    _kills.paint(canvas, Offset(rightX, coinY + _coins.size.height + 2 * u), ax: 1);

    // Kill feed below.
    var fy = coinY + _coins.size.height + 20 * u;
    for (final f in _feed) {
      f.painter.paint(canvas, Offset(rightX, fy), ax: 1);
      fy += 14 * u;
    }

    // ---------------------------------------------------- boss bar
    // Wave boss, or the secret boss when it shows up mid-wave.
    final boss = game.waves.boss ?? game.waves.secretBoss;
    if (boss != null && !boss.dead && !boss.inEntrance) {
      final bw = math.min(w * 0.42, 420 * u);
      final bx = (w - bw) / 2;
      final by = pad + 18 * u;
      if (!identical(_styledBoss, boss)) {
        _styledBoss = boss;
        _bossName.style = _style(13, boss.def.accent, w: FontWeight.w900, spacing: 3);
      }
      _bossName.set(boss.def.name);
      _bossName.paint(canvas, Offset(w / 2, by - 2 * u), ax: 0.5, ay: 1);
      _bar(canvas, Rect.fromLTWH(bx, by, bw, 10 * u), boss.healthFraction, boss.def.accent, segments: boss.def.phaseThresholds);
      final status = boss.isVulnerable ? '  •  VULNERABLE' : (boss.armorMultiplier < 1 ? '  •  ARMORED' : '');
      _bossPhase.set('PHASE ${boss.phase}/${boss.def.phaseCount}$status');
      _bossPhase.paint(canvas, Offset(w / 2, by + 13 * u), ax: 0.5);
    }

    // ---------------------------------------------------- weapon panel
    final wpn = game.weapons;
    final wx = l.weaponPanelRight;
    final wy = h - pad - 46 * u;
    if (!identical(_styledWeapon, wpn.current)) {
      _styledWeapon = wpn.current;
      _weaponName.style = _style(10, wpn.current.def.color, spacing: 2);
    }
    final ammoType = wpn.activeAmmo;
    _weaponName.set(ammoType == null ? wpn.current.def.name : '${wpn.current.def.name} • ${AmmoConfig.of(ammoType).name} ${wpn.specialRounds}');
    _weaponName.paint(canvas, Offset(wx, wy), ax: 1);
    _ammo.set(wpn.isReloading ? '--' : '${wpn.ammo}');
    _ammo.paint(canvas, Offset(wx - 26 * u, wy + 12 * u), ax: 1);
    _mag.set('/${wpn.magazine}');
    _mag.paint(canvas, Offset(wx, wy + 20 * u), ax: 1);
    // Magazine pips / reload bar.
    final barW = 90 * u;
    final bar = Rect.fromLTWH(wx - barW, wy + 38 * u, barW, 3 * u);
    if (wpn.isReloading) {
      _bar(canvas, bar, wpn.reloadProgress, Palette.amber);
    } else {
      _bar(canvas, bar, wpn.magazine == 0 ? 0 : wpn.ammo / wpn.magazine, wpn.current.def.color);
    }

    // ---------------------------------------------------- toasts
    var ty = pad + (boss != null ? 56 : 8) * u;
    for (final t in _toasts) {
      final slide = math.min(1.0, t.t * 5) * math.min(1.0, (3.2 - t.t) * 4);
      final tw = math.max(t.bodyText.size.width, t.titleText.size.width) + 28 * u;
      final th = (t.sub != null ? 44 : 34) * u;
      final rect = Rect.fromLTWH((w - tw) / 2, ty - (1 - slide) * 20 * u, tw, th);
      _fill.color = Palette.panel.withValues(alpha: 0.92 * slide);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(6 * u)), _fill);
      _stroke
        ..color = t.color.withValues(alpha: 0.8 * slide)
        ..strokeWidth = 1.5;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(6 * u)), _stroke);
      t.titleText.paint(canvas, Offset(w / 2, rect.top + 4 * u), ax: 0.5);
      t.bodyText.paint(canvas, Offset(w / 2, rect.top + 15 * u), ax: 0.5);
      if (t.sub != null) t.subText.paint(canvas, Offset(w / 2, rect.top + 31 * u), ax: 0.5);
      ty += th + 6 * u;
    }

    // ---------------------------------------------------- banner
    if (_bannerT >= 0) {
      final inT = math.min(1.0, _bannerT * 4);
      final outT = math.min(1.0, (_bannerDuration - _bannerT) * 3);
      final a = math.min(inT, outT);
      final cy = h * 0.32;
      _fill.color = Palette.void0.withValues(alpha: 0.55 * a);
      canvas.drawRect(Rect.fromLTWH(0, cy - 34 * u, w, 78 * u), _fill);
      _stroke
        ..color = _bannerColor.withValues(alpha: 0.8 * a)
        ..strokeWidth = 1.5;
      final lw = w * 0.5 * inT;
      canvas.drawLine(Offset(w / 2 - lw, cy - 34 * u), Offset(w / 2 + lw, cy - 34 * u), _stroke);
      canvas.drawLine(Offset(w / 2 - lw, cy + 44 * u), Offset(w / 2 + lw, cy + 44 * u), _stroke);
      canvas.save();
      canvas.translate(w / 2, cy);
      final s = 0.85 + 0.15 * inT;
      canvas.scale(s * u.clamp(0.8, 1.3), s * u.clamp(0.8, 1.3));
      _bannerTitle.paint(canvas, Offset.zero, ax: 0.5, ay: 0.55);
      _bannerSub.paint(canvas, const Offset(0, 26), ax: 0.5);
      canvas.restore();
    }

    if (_flashT >= 0) {
      final a = math.min(1.0, (1.6 - _flashT) * 3);
      if (a > 0.05) {
        canvas.save();
        canvas.translate(w / 2, h * 0.62);
        final s = 1 + math.max(0, 0.3 - _flashT) * 1.5;
        canvas.scale(s, s);
        _flash.paint(canvas, Offset.zero, ax: 0.5, ay: 0.5);
        canvas.restore();
      }
    }

    if (_levelUpT >= 0) {
      final a = math.min(1.0, (2 - _levelUpT) * 2);
      if (a > 0.05) {
        canvas.save();
        canvas.translate(w / 2, h * 0.2 - _levelUpT * 10);
        final s = 1 + math.max(0, 0.4 - _levelUpT) * 2;
        canvas.scale(s * u.clamp(0.8, 1.3), s * u.clamp(0.8, 1.3));
        _levelUp.paint(canvas, Offset.zero, ax: 0.5, ay: 0.5);
        canvas.restore();
      }
    }
  }

  Size _vignetteSize = Size.zero;
  final Paint _darkVignette = Paint();

  /// Slow drifting fog banks (forest). Flat translucent ovals: no blur, so
  /// it stays cheap on phones.
  /// Blackout: the screen goes dark except a pool of light around the
  /// player (positioned from the camera, so it follows smoothly).
  void _renderDarkness(Canvas canvas, double w, double h) {
    final dark = game.waveEvents.darkness;
    if (dark <= 0) return;
    final cam = game.camera.viewfinder;
    final zoom = cam.zoom;
    final p = game.player.position;
    final center = Offset(w / 2 + (p.x - cam.position.x) * zoom, h / 2 + (p.y - ViewConfig.bodyLift - cam.position.y) * zoom);
    final r = WaveEventConfig.lightRadius * game.mods.lightMul * zoom;
    final flicker = 1 + math.sin(_time * 17) * 0.015 + math.sin(_time * 5.3) * 0.02;
    _darkPaint.shader = Gradient.radial(
      center,
      r * 1.6 * flicker,
      [const Color(0x00000000), Color.fromARGB((235 * dark).round(), 4, 4, 6)],
      [0.45, 1],
    );
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _darkPaint);
  }

  final Paint _nightPaint = Paint();

  /// Night: a cold blue dusk over the arena with a wide pool of light around
  /// the player (lighter than a blackout, which draws on top when active).
  void _renderNight(Canvas canvas, double w, double h) {
    final n = game.nightness;
    if (n <= 0.01) return;
    final cam = game.camera.viewfinder;
    final zoom = cam.zoom;
    final p = game.player.position;
    final center = Offset(w / 2 + (p.x - cam.position.x) * zoom, h / 2 + (p.y - ViewConfig.bodyLift - cam.position.y) * zoom);
    final r = DayNightConfig.lightRadius * game.mods.lightMul * zoom;
    final a = (255 * DayNightConfig.nightShade * n).round();
    _nightPaint.shader = Gradient.radial(
      center,
      r * 1.5,
      [Color.fromARGB((a * 0.15).round(), 10, 16, 40), Color.fromARGB(a, 6, 10, 28)],
      [0.4, 1],
    );
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _nightPaint);
  }

  void _renderFog(Canvas canvas, double w, double h, double strength) {
    for (var i = 0; i < 6; i++) {
      final speed = 0.012 + i * 0.004;
      final x = ((i * 0.37 + _time * speed) % 1.4 - 0.2) * w;
      final y = h * (0.12 + 0.16 * i) + math.sin(_time * 0.2 + i * 1.9) * h * 0.05;
      final rw = w * (0.45 + 0.08 * (i % 3)), rh = h * (0.22 + 0.05 * (i % 2));
      // One shared unit gradient, stretched into an oval per bank.
      if (_fogStrength != strength) {
        _fogStrength = strength;
        _fogPaint.shader = null;
      }
      _fogPaint.shader ??= Gradient.radial(
        Offset.zero,
        100,
        [Color.fromARGB((46 * strength).round(), 190, 200, 190), const Color(0x00BEC8BE)],
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(rw / 200, rh / 200);
      canvas.drawCircle(Offset.zero, 100, _fogPaint);
      canvas.restore();
    }
  }

  late final CachedText _escortLabel = CachedText(_style(10, Palette.toxin, spacing: 1.5));
  late final CachedText _storyLabel = CachedText(_style(10, Palette.white, spacing: 1.5));
  late final CachedText _sideLabel = CachedText(_style(10, Palette.coin, spacing: 1.5));

  /// Side objective: name, time left and an edge arrow to it.
  double _renderSide(Canvas canvas, double x, double y, double u, double w, double h) {
    final o = game.sides.active;
    if (o == null) return y;
    final what = o.kind == SideKind.radio ? '  •  ${(o.progress * 100).round()}%' : '';
    _sideLabel.set('${SideConfig.title(o.kind)}  •  ${o.timeLeft.ceil()}s$what');
    _sideLabel.paint(canvas, Offset(x, y));
    y += _sideLabel.size.height + 2 * u;
    _bar(canvas, Rect.fromLTWH(x, y, 150 * u, 4 * u), o.timeLeft / o.total, Palette.coin);
    y += 10 * u;
    _edgeArrow(canvas, o.position, Palette.coin, 12 * u, w, h);
    return y;
  }
  final Paint _arrow = Paint();

  /// Story stage: objective line with a progress bar, and an edge arrow to
  /// the hold zone or nearest nest.
  double _renderStory(Canvas canvas, double x, double y, double u, double w, double h) {
    final s = game.story;
    if (s == null) return y;
    _storyLabel.set(s.objectiveText);
    _storyLabel.paint(canvas, Offset(x, y));
    y += _storyLabel.size.height + 2 * u;
    if (s.stage.goal != StoryGoal.boss) {
      _bar(canvas, Rect.fromLTWH(x, y, 150 * u, 5 * u), s.fraction, Palette.accent);
      y += 11 * u;
    }
    final target = s.pointer;
    if (target != null && !s.completed) _edgeArrow(canvas, target, Palette.accent, 12 * u, w, h);
    return y;
  }

  /// Arrow on the screen edge pointing at an off-screen world position.
  void _edgeArrow(Canvas canvas, Vector2 target, Color color, double size, double w, double h) {
    final cam = game.camera.viewfinder;
    final s = Offset(w / 2 + (target.x - cam.position.x) * cam.zoom, h / 2 + (target.y - cam.position.y) * cam.zoom);
    const m = 40.0;
    if (s.dx > m && s.dx < w - m && s.dy > m && s.dy < h - m) return;
    final c = Offset(w / 2, h / 2);
    final dir = s - c;
    final scale = math.min((w / 2 - m) / dir.dx.abs().clamp(0.001, double.infinity), (h / 2 - m) / dir.dy.abs().clamp(0.001, double.infinity));
    final at = c + dir * scale;
    final a = math.atan2(dir.dy, dir.dx);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(a);
    _arrow.color = color.withValues(alpha: 0.85 + 0.15 * math.sin(_time * 6));
    canvas.drawPath(
        Path()
          ..moveTo(size, 0)
          ..lineTo(-size * 0.6, -size * 0.7)
          ..lineTo(-size * 0.3, 0)
          ..lineTo(-size * 0.6, size * 0.7)
          ..close(),
        _arrow);
    canvas.restore();
  }

  /// Escort mode: survivor health, checkpoint count and edge arrows pointing
  /// at the survivor and the next checkpoint when they are off screen.
  /// Returns the y where the next HUD block starts.
  double _renderEscort(Canvas canvas, double x, double y, double u, double w, double h) {
    final esc = game.escort;
    if (esc == null) return y;
    final npc = esc.npc;
    _escortLabel.set(npc.waiting && !npc.dead ? 'SURVIVOR WAITING  •  CHECKPOINT ${esc.checkpointsReached + 1}' : 'SURVIVOR  •  CHECKPOINT ${esc.checkpointsReached + 1}');
    _escortLabel.paint(canvas, Offset(x, y));
    y += _escortLabel.size.height + 2 * u;
    _bar(canvas, Rect.fromLTWH(x, y, 150 * u, 6 * u), npc.healthFraction, npc.healthFraction < 0.3 ? Palette.red : Palette.toxin);
    y += 12 * u;

    if (!npc.dead) _edgeArrow(canvas, npc.position, Palette.toxin, 14 * u, w, h);
    _edgeArrow(canvas, esc.nextCheckpoint, Palette.white, 10 * u, w, h);
    return y;
  }

  /// Kill streak counter and timed power-ups, under the XP bar.
  void _renderStatus(Canvas canvas, double x, double y, double u) {
    final g = game;
    if (g.streak >= StreakConfig.showFrom) {
      _streak.set('x${g.streak} STREAK');
      _streak.paint(canvas, Offset(x, y));
      final bonus = (StreakConfig.coinBonus(g.streak) * 100).round();
      if (bonus > 0) {
        _streakSub.set('+$bonus% COINS');
        _streakSub.paint(canvas, Offset(x + _streak.size.width + 6 * u, y + 5 * u));
      }
      y += _streak.size.height + 2 * u;
      _bar(canvas, Rect.fromLTWH(x, y, 90 * u, 3 * u), (g.streakTimer / StreakConfig.window).clamp(0.0, 1.0), Palette.amber);
      y += 8 * u;
    }
    final m = g.mods;
    var i = 0;
    void buff(String label, double left, Color color) {
      if (left <= 0) return;
      final t = _buffs[i++];
      t.set('$label  ${left.ceil()}s');
      _bar(canvas, Rect.fromLTWH(x, y + t.size.height + 1 * u, 90 * u, 3 * u), (left / PickupConfig.buffSeconds).clamp(0.0, 1.0), color);
      t.paint(canvas, Offset(x, y));
      y += t.size.height + 8 * u;
    }

    buff(PickupKind.doubleDamage.label, m.doubleDamage, PickupSystem.colorOf(PickupKind.doubleDamage));
    buff(PickupKind.haste.label, m.haste, PickupSystem.colorOf(PickupKind.haste));
    buff(PickupKind.infiniteAmmo.label, m.infiniteAmmo, PickupSystem.colorOf(PickupKind.infiniteAmmo));
  }

  void _renderVignette(Canvas canvas, double w, double h) {
    // Constant dark vignette for a gritty, claustrophobic mood (shader is
    // rebuilt only when the screen size changes).
    if (_vignetteSize != Size(w, h)) {
      _vignetteSize = Size(w, h);
      _darkVignette.shader = Gradient.radial(
        Offset(w / 2, h / 2),
        math.max(w, h) * 0.7,
        [const Color(0x00000000), Color.fromARGB((0x8C * game.map.vignette).round().clamp(0, 235), 0, 0, 0)],
        [0.5, 1],
      );
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _darkVignette);
    final fogWave = game.waves.special?.darkness ?? 0;
    final fog = math.max(game.map.fog, fogWave > 0 ? 2.5 : 0.0);
    if (fog > 0) _renderFog(canvas, w, h, fog);

    final low = game.player.healthFraction < 0.3 && !game.player.isDead;
    final pulse = low ? (0.25 + 0.15 * math.sin(_time * 6)) : 0.0;
    final a = math.max(_damageFlash * 0.55, pulse);
    if (a <= 0.01) return;
    final rect = Rect.fromLTWH(0, 0, w, h);
    _vignette.shader = Gradient.radial(
      Offset(w / 2, h / 2),
      math.max(w, h) * 0.65,
      [const Color(0x00FF0000), Palette.red.withValues(alpha: a)],
      [0.55, 1],
    );
    canvas.drawRect(rect, _vignette);
  }

  void _bar(Canvas canvas, Rect r, double frac, Color color, {List<double>? segments}) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
    _fill.color = const Color(0xAA05080F);
    canvas.drawRRect(rr, _fill);
    if (frac > 0) {
      _fill.color = color;
      canvas.save();
      canvas.clipRRect(rr);
      canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width * frac.clamp(0, 1), r.height), _fill);
      _fill.color = const Color(0x33FFFFFF);
      canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width * frac.clamp(0, 1), r.height * 0.4), _fill);
      canvas.restore();
    }
    if (segments != null) {
      _stroke
        ..color = const Color(0xAA000000)
        ..strokeWidth = 2;
      for (final s in segments) {
        final x = r.left + r.width * s;
        canvas.drawLine(Offset(x, r.top), Offset(x, r.bottom), _stroke);
      }
    }
    _stroke
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    canvas.drawRRect(rr, _stroke);
  }

  void _drawCoin(Canvas canvas, Offset c, double r) {
    _fill.color = Palette.coin;
    canvas.drawCircle(c, r, _fill);
    _stroke
      ..color = const Color(0xFF9A7A10)
      ..strokeWidth = 1.5;
    canvas.drawCircle(c, r * 0.6, _stroke);
  }
}
