import 'dart:math' as math;

import 'package:flame/components.dart';


import '../../../core/utils/math_utils.dart';
import 'enemy.dart';

/// Decides where an enemy wants to move. Writes a direction (length 0..1)
/// into [out]; the enemy applies speed, separation and steering.
abstract class EnemyBrain {
  void desired(Enemy e, double dt, Vector2 out);

  /// Called after the enemy performs an attack (e.g. to reposition).
  void onAttacked(Enemy e) {}
}

/// Walk straight at the player (or the escorted survivor).
class ChaseBrain extends EnemyBrain {
  @override
  void desired(Enemy e, double dt, Vector2 out) {
    final g = e.goal;
    e.steerTo(g.x, g.y, out);
  }
}

/// Keep a preferred distance: approach when far, back off when close,
/// strafe in between (Spitter, Necromorph, Plague Summoner).
class KiteBrain extends EnemyBrain {
  KiteBrain(this.preferred) : _strafeDir = math.Random().nextBool() ? 1 : -1;

  final double preferred;
  double _strafeDir;
  double _strafeTimer = 0;

  @override
  void desired(Enemy e, double dt, Vector2 out) {
    final p = e.game.player.position;
    final dx = p.x - e.position.x, dy = p.y - e.position.y;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d < 0.001) {
      out.setZero();
      return;
    }
    // Hide behind a brute or riot shield when one is close.
    final nx = dx / d, ny = dy / d;
    _strafeTimer -= dt;
    if (_strafeTimer <= 0) {
      _strafeTimer = 1.5 + math.Random().nextDouble() * 2;
      _strafeDir = -_strafeDir;
    }
    if (d > preferred + 50) {
      e.steerTo(p.x, p.y, out);
    } else if (d < preferred - 70) {
      // Retreat (repositions when the player approaches).
      out.setValues(-nx * 1.0 + -ny * 0.3 * _strafeDir, -ny * 1.0 + nx * 0.3 * _strafeDir);
      if (out.length2 > 1) out.normalize();
    } else {
      out.setValues(-ny * _strafeDir * 0.55, nx * _strafeDir * 0.55);
    }
  }
}

/// Approach from the player's side or rear, then strike; after attacking,
/// break away and pick a new flank (Stalker, Shadow Hunter, Venom Stalker).
class FlankBrain extends EnemyBrain {
  FlankBrain({this.strikeDistance = 0}) : _side = math.Random().nextBool() ? 1 : -1;

  /// When > 0, the brain holds at this distance instead of closing in
  /// (ranged flankers).
  final double strikeDistance;
  int _side;
  double _retreat = 0;
  double _retreatAngle = 0;

  @override
  void onAttacked(Enemy e) {
    _retreat = 0.9;
    _retreatAngle = e.angleToPlayer() + math.pi + (math.Random().nextDouble() - 0.5) * 1.6;
    _side = -_side;
  }

  @override
  void desired(Enemy e, double dt, Vector2 out) {
    if (_retreat > 0) {
      _retreat -= dt;
      out.setValues(math.cos(_retreatAngle), math.sin(_retreatAngle));
      return;
    }
    final player = e.game.player;
    final p = player.position;
    final d = e.position.distanceTo(p);

    final close = strikeDistance > 0 ? strikeDistance : e.def.attackRange + 70;
    if (d < close) {
      if (strikeDistance > 0) {
        // Ranged flanker: orbit at strike distance.
        final a = e.angleToPlayer();
        out.setValues(-math.sin(a) * _side, math.cos(a) * _side);
      } else {
        out
          ..setValues(p.x - e.position.x, p.y - e.position.y)
          ..normalize();
      }
      return;
    }
    // Target point behind/beside the player relative to their facing.
    final flankAngle = player.aimAngle + math.pi + _side * 1.1;
    final r = math.max(close * 0.9, 110);
    final tx = p.x + math.cos(flankAngle) * r;
    final ty = p.y + math.sin(flankAngle) * r;
    out.setValues(tx - e.position.x, ty - e.position.y);
    if (out.length2 < 400) {
      out
        ..setValues(p.x - e.position.x, p.y - e.position.y)
        ..normalize();
    } else {
      out.normalize();
      // Slight weave makes movement less predictable.
      final w = math.sin(e.animTime * 3.1 + e.seed) * 0.35;
      final ox = out.x, oy = out.y;
      out.setValues(ox - oy * w, oy + ox * w);
      out.normalize();
    }
    // Avoid walking straight through the player's line of fire.
    final toE = wrapAngle(math.atan2(e.position.y - p.y, e.position.x - p.x) - player.aimAngle);
    if (toE.abs() < 0.5) {
      final ox = out.x, oy = out.y;
      out.setValues(ox - oy * _side * 0.8, oy + ox * _side * 0.8);
      out.normalize();
    }
  }
}
