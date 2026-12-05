import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/config/economy_config.dart';
import '../../core/config/elite_config.dart';
import '../../core/config/pickup_config.dart';
import '../../core/theme/palette.dart';
import '../../models/statistics_model.dart';
import '../components/enemies/hostile.dart';
import '../void_survivor_game.dart';

class _Pickup {
  _Pickup(this.kind, this.x, this.y);
  final PickupKind kind;
  double x, y;
  double age = 0;
}

/// Drops on the ground: spawning, magnet pull, collection and drawing.
/// One component draws all of them.
class PickupSystem extends Component with HasGameReference<VoidSurvivorGame> {
  PickupSystem({math.Random? random})
      : _rnd = random ?? math.Random(),
        super(priority: 22);

  final math.Random _rnd;
  final List<_Pickup> _items = [];
  int _killsSinceDrop = 0;

  final Paint _fill = Paint();
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _shadow = Paint()
    ..color = const Color(0x66000000)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

  int get count => _items.length;
  int collected = 0;

  /// Rolls a drop for a killed hostile.
  void onKill(Hostile h) {
    if (!game.mods.pickupsEnabled) return;
    if (h.isBoss) {
      spawn(_pick(healing: true), h.position.x - 30, h.position.y);
      spawn(PickupKind.ammo, h.position.x + 30, h.position.y);
      for (var i = 2; i < PickupConfig.bossDrops; i++) {
        spawn(_pick(), h.position.x, h.position.y + 34.0 * (i - 1));
      }
      return;
    }
    if (h.summoned) return;
    _killsSinceDrop++;
    final chance = h.isElite
        ? EliteConfig.dropChance
        : (h.isHybrid ? PickupConfig.hybridDropChance : PickupConfig.dropChance) * game.mods.dropMul;
    if (_rnd.nextDouble() < chance || _killsSinceDrop >= PickupConfig.pityKills) {
      spawn(_pick(), h.position.x, h.position.y);
    }
  }

  PickupKind _pick({bool healing = false}) {
    final canHeal = game.mods.healingEnabled;
    if (healing && canHeal) return PickupKind.medkit;
    var total = 0;
    for (final k in PickupKind.values) {
      if (k.isHealing && !canHeal) continue;
      total += k.weight;
    }
    var roll = _rnd.nextInt(total);
    for (final k in PickupKind.values) {
      if (k.isHealing && !canHeal) continue;
      roll -= k.weight;
      if (roll < 0) return k;
    }
    return PickupKind.coins;
  }

  void spawn(PickupKind kind, double x, double y) {
    if (_items.length >= PickupConfig.maxOnField) _items.removeAt(0);
    final pos = Vector2(x, y);
    game.obstacles?.pushOut(pos, 14);
    _items.add(_Pickup(kind, pos.x, pos.y));
    _killsSinceDrop = 0;
  }

  @override
  void update(double dt) {
    final p = game.player;
    if (p.isDead) return;
    final reach = PickupConfig.collectRadius * game.mods.pickupRadiusMul;
    final attract = PickupConfig.attractRadius * game.mods.pickupRadiusMul;
    for (var i = _items.length - 1; i >= 0; i--) {
      final it = _items[i];
      it.age += dt;
      if (it.age >= PickupConfig.lifetime) {
        _items.removeAt(i);
        continue;
      }
      final dx = p.position.x - it.x, dy = p.position.y - it.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d <= reach) {
        _items.removeAt(i);
        _collect(it);
      } else if (d <= attract && it.age > 0.25) {
        final step = math.min(d, PickupConfig.attractSpeed * dt);
        it.x += dx / d * step;
        it.y += dy / d * step;
      }
    }
  }

  /// Closest drop within [range] of (x, y), for the dog to fetch.
  Vector2? nearest(double x, double y, double range) {
    _Pickup? best;
    var bestD = range * range;
    for (final it in _items) {
      final d = (it.x - x) * (it.x - x) + (it.y - y) * (it.y - y);
      if (d < bestD) {
        bestD = d;
        best = it;
      }
    }
    return best == null ? null : Vector2(best.x, best.y);
  }

  /// Collects every drop within [r] of (x, y) on the player's behalf.
  int collectAt(double x, double y, double r) {
    var n = 0;
    for (var i = _items.length - 1; i >= 0; i--) {
      final it = _items[i];
      if ((it.x - x) * (it.x - x) + (it.y - y) * (it.y - y) <= r * r) {
        _items.removeAt(i);
        _collect(it);
        n++;
      }
    }
    return n;
  }

  void _collect(_Pickup it) {
    game.runStats.delta.addCounter(StatKeys.pickupsCollected);
    final g = game;
    final p = g.player;
    collected++;
    switch (it.kind) {
      case PickupKind.medkit:
        p.heal(p.stats.maxHealth * PickupConfig.medkitFraction * game.mods.medkitMul * game.mods.skillMedkitMul);
      case PickupKind.ammo:
        g.weapons.refillAll();
        g.weapons.grenades = math.min(GrenadeConfig.runCap, g.weapons.grenades + 1);
      case PickupKind.doubleDamage:
        g.mods.doubleDamage = PickupConfig.buffSeconds;
      case PickupKind.haste:
        g.mods.haste = PickupConfig.buffSeconds;
      case PickupKind.infiniteAmmo:
        g.mods.infiniteAmmo = PickupConfig.buffSeconds;
        g.weapons.refillAll();
      case PickupKind.coins:
        g.grantRewards(PickupConfig.coinsBase + PickupConfig.coinsPerWave * g.waves.wave, 0, at: p.position);
    }
    final c = colorOf(it.kind);
    g.effects.text(it.kind.label, p.position.x, p.headY - 8, c, size: 13, life: 1.0);
    g.effects.ring(p.position.x, p.position.y, 46, c, life: 0.35);
    g.effects.sparkle(it.x, it.y, c, amount: 8, force: 110);
    g.audio.pickup();
    g.haptics.light();
  }

  static Color colorOf(PickupKind k) => switch (k) {
        PickupKind.medkit => const Color(0xFFD8D2C2),
        PickupKind.ammo => const Color(0xFF9A8F55),
        PickupKind.doubleDamage => const Color(0xFFC0392B),
        PickupKind.haste => const Color(0xFFD9A441),
        PickupKind.infiniteAmmo => const Color(0xFF6FA8C7),
        PickupKind.coins => Palette.coin,
      };

  @override
  void render(Canvas canvas) {
    final view = game.camera.visibleWorldRect.inflate(30);
    for (final it in _items) {
      if (!view.contains(Offset(it.x, it.y))) continue;
      final left = PickupConfig.lifetime - it.age;
      if (left < 4 && (left * 6).floor().isOdd) continue; // blink before vanishing
      final pop = math.min(1.0, it.age / 0.18);
      final bob = math.sin(it.age * 4) * 2;
      canvas.drawOval(Rect.fromCenter(center: Offset(it.x + 2, it.y + 9), width: 24, height: 9), _shadow);
      canvas.save();
      canvas.translate(it.x, it.y - 2 + bob);
      canvas.scale(pop);
      _draw(canvas, it.kind, it.age);
      canvas.restore();
    }
  }

  void _box(Canvas c, Color body, Color edge) {
    final r = RRect.fromRectAndRadius(const Rect.fromLTWH(-11, -9, 22, 18), const Radius.circular(3));
    _fill.color = body;
    c.drawRRect(r, _fill);
    _stroke
      ..color = edge
      ..strokeWidth = 1.5;
    c.drawRRect(r, _stroke);
  }

  void _draw(Canvas c, PickupKind kind, double age) {
    final col = colorOf(kind);
    // Ground ring so drops read against any floor.
    _stroke
      ..color = col.withValues(alpha: 0.35 + 0.2 * math.sin(age * 5))
      ..strokeWidth = 1.5;
    c.drawCircle(Offset.zero, 17, _stroke);
    switch (kind) {
      case PickupKind.medkit:
        _box(c, const Color(0xFFD8D2C2), const Color(0xFF8C8778));
        _fill.color = const Color(0xFFB02A22);
        c.drawRect(const Rect.fromLTWH(-2.5, -6, 5, 12), _fill);
        c.drawRect(const Rect.fromLTWH(-6, -2.5, 12, 5), _fill);
      case PickupKind.ammo:
        _box(c, const Color(0xFF4F5638), const Color(0xFF2C301F));
        _fill.color = const Color(0xFFC9A64B);
        for (var i = -1; i <= 1; i++) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * 6.0 - 1.5, -5, 3, 10), const Radius.circular(1.5)), _fill);
        }
      case PickupKind.doubleDamage:
        _box(c, const Color(0xFF3A1512), const Color(0xFFC0392B));
        _stroke
          ..color = const Color(0xFFE8DCC8)
          ..strokeWidth = 2;
        c.drawLine(const Offset(-6, -4), const Offset(-1, 4), _stroke);
        c.drawLine(const Offset(-1, -4), const Offset(-6, 4), _stroke);
        c.drawLine(const Offset(2, -4), const Offset(7, -4), _stroke);
        c.drawLine(const Offset(7, -4), const Offset(2, 4), _stroke);
        c.drawLine(const Offset(2, 4), const Offset(7, 4), _stroke);
      case PickupKind.haste:
        _box(c, const Color(0xFF3B2F12), const Color(0xFFD9A441));
        final bolt = Path()
          ..moveTo(2, -7)
          ..lineTo(-5, 1)
          ..lineTo(-1, 1)
          ..lineTo(-2, 7)
          ..lineTo(5, -1)
          ..lineTo(1, -1)
          ..close();
        _fill.color = const Color(0xFFF0C660);
        c.drawPath(bolt, _fill);
      case PickupKind.infiniteAmmo:
        _box(c, const Color(0xFF16242C), const Color(0xFF6FA8C7));
        _stroke
          ..color = const Color(0xFFBFDCEA)
          ..strokeWidth = 2;
        c.drawCircle(const Offset(-4, 0), 3.5, _stroke);
        c.drawCircle(const Offset(4, 0), 3.5, _stroke);
      case PickupKind.coins:
        _fill.color = const Color(0xFF6B5326);
        c.drawOval(const Rect.fromLTWH(-9, -5, 18, 15), _fill);
        _fill.color = const Color(0xFF8A6C33);
        c.drawRect(const Rect.fromLTWH(-4, -9, 8, 5), _fill);
        _fill.color = Palette.coin;
        c.drawCircle(const Offset(0, 2), 4, _fill);
    }
  }
}
