import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../models/boss_model.dart';
import 'abomination.dart';
import 'boss.dart';
import 'colossus.dart';
import 'necromancer.dart';
import 'pale_king.dart';
import 'nightmare.dart';
import 'plague_queen.dart';
import 'void_titan.dart';

class BossFactory {
  const BossFactory._();

  /// [random] lets tests make attack selection deterministic.
  static Boss create(BossType type, int cycle, Vector2 position, {math.Random? random}) => switch (type) {
        BossType.abomination => Abomination(cycle: cycle, position: position, random: random),
        BossType.plagueQueen => PlagueQueen(cycle: cycle, position: position, random: random),
        BossType.colossus => Colossus(cycle: cycle, position: position, random: random),
        BossType.nightmare => Nightmare(cycle: cycle, position: position, random: random),
        BossType.necromancer => Necromancer(cycle: cycle, position: position, random: random),
        BossType.voidTitan => VoidTitan(cycle: cycle, position: position, random: random),
        BossType.paleKing => PaleKing(cycle: cycle, position: position, random: random),
      };
}
