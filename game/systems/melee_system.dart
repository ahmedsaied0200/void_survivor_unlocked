import 'dart:math' as math;
import 'dart:ui' show Color;

import '../../models/melee_model.dart';
import '../components/enemies/enemy.dart';
import '../components/enemies/hostile.dart';
import '../game_events.dart';
import '../void_survivor_game.dart';

/// The carried melee weapon: strikes on its own whenever an infected is
/// within reach, independent of the firearm.
class MeleeSystem {
  MeleeSystem(this.game, this.stats);

  final VoidSurvivorGame game;

  /// Null when no melee weapon is carried.
  final MeleeStats? stats;

  double _cooldown = 0;
  final math.Random _rnd = math.Random();

  /// Strikes landed this run (for tests and stats).
  int strikes = 0;

  void update(double dt) {
    final s = stats;
    final player = game.player;
    if (s == null || player.isDead) return;
    _cooldown = math.max(0, _cooldown - dt);
    if (_cooldown > 0) return;

    final target = _closestInReach(s.def);
    if (target == null) {
      player.meleeActive = false;
      return;
    }
    final p = player.position;
    final aim = math.atan2(target.position.y - p.y, target.position.x - p.x);
    _strike(s, aim);
    _cooldown = s.def.continuous ? s.def.tickSeconds : s.cooldown;
  }

  Hostile? _closestInReach(MeleeDef d) {
    final p = game.player.position;
    final pr = game.player.radius;
    Hostile? best;
    var bestD = double.infinity;
    for (final h in game.grid.query(p.x, p.y, d.reach + pr + 40)) {
      if (!h.targetable) continue;
      final dist = h.position.distanceTo(p) - h.radius - pr;
      if (dist <= d.reach && dist < bestD) {
        bestD = dist;
        best = h;
      }
    }
    return best;
  }

  void _strike(MeleeStats s, double aim) {
    final d = s.def;
    final player = game.player;
    final mods = game.mods;
    final p = player.position;
    final half = d.arcDegrees * math.pi / 360;

    bool inArc(double x, double y, double radius) {
      final dx = x - p.x, dy = y - p.y;
      final dist = math.sqrt(dx * dx + dy * dy) - radius - player.radius;
      if (dist > d.reach) return false;
      // Anything touching the survivor is always hit.
      if (dist <= 2) return true;
      var diff = (math.atan2(dy, dx) - aim) % (math.pi * 2);
      if (diff > math.pi) diff -= math.pi * 2;
      return diff.abs() <= half;
    }

    var hits = 0;
    for (final h in List<Hostile>.of(game.grid.query(p.x, p.y, d.reach + player.radius + 40))) {
      if (h.dead || !inArc(h.position.x, h.position.y, h.radius)) continue;
      final (mul, crit) = mods.rollDamage(_rnd, player.healthFraction);
      h.applyDamage(s.damage * mul, via: DamageVia.melee, knock: d.knockback, from: p);
      if (d.stunSeconds > 0 && h is Enemy && !h.dead) h.lock(d.stunSeconds);
      if (crit) game.effects.text('CRIT', h.position.x, h.headY - 12, const Color(0xFFC57B2E), size: 12, life: 0.5);
      if (!d.continuous || _rnd.nextDouble() < 0.4) {
        game.effects.blood(h.position.x, h.hitY, const Color(0xFF6E120E), amount: d.continuous ? 2 : 5, force: 150);
      }
      hits++;
    }
    final obs = game.obstacles;
    if (obs != null) {
      for (final o in obs.items) {
        if (o.alive && o.isBarrel && inArc(o.x, o.y, o.r)) obs.damage(o, s.damage);
      }
    }
    if (hits == 0) return;
    strikes++;
    player.onMelee(aim, continuous: d.continuous);
    if (!d.continuous) {
      game.combat.addSlash(p.x, p.y, aim, d.reach + player.radius, half);
      game.audio.melee();
      game.haptics.light();
    } else if (strikes % 3 == 0) {
      game.audio.melee();
    }
  }
}
