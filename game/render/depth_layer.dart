import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/config/view_config.dart';
import '../void_survivor_game.dart';

/// Anything that stands up from the ground and must be drawn in depth order
/// with the other standing things (characters, cover).
mixin DepthSprite on Component {
  /// Ground y used for sorting: larger = closer to the camera = drawn later.
  double get depthY;

  /// Ground x (for culling).
  double get depthX;

  /// How far the sprite reaches above its ground point (for culling).
  double get spriteHeight;

  /// Draws the sprite in world coordinates.
  void paintSprite(Canvas canvas);

  @override
  void onMount() {
    super.onMount();
    final g = findGame();
    if (g is VoidSurvivorGame) g.depth.register(this);
  }

  @override
  void onRemove() {
    final g = findGame();
    if (g is VoidSurvivorGame) g.depth.unregister(this);
    super.onRemove();
  }
}


class _Entry {
  double y = 0;
  DepthSprite? sprite;
  int obstacle = -1;
}

/// Draws every standing thing sorted by ground y, so characters walk behind
/// and in front of each other and of cover. The sprites themselves draw
/// nothing in Flame's normal pass.
class DepthLayer extends Component with HasGameReference<VoidSurvivorGame> {
  DepthLayer() : super(priority: 30);

  final List<DepthSprite> _sprites = [];
  final List<_Entry> _pool = [];
  final List<_Entry> _order = [];

  int get count => _sprites.length;

  void register(DepthSprite s) {
    if (!_sprites.contains(s)) _sprites.add(s);
  }

  void unregister(DepthSprite s) => _sprites.remove(s);

  _Entry _take(int i) {
    while (_pool.length <= i) {
      _pool.add(_Entry());
    }
    return _pool[i];
  }

  @override
  void render(Canvas canvas) {
    final view = game.camera.visibleWorldRect;
    const m = ViewConfig.cullMargin;
    _order.clear();
    var n = 0;
    for (final s in _sprites) {
      final x = s.depthX, y = s.depthY;
      if (x < view.left - m - 200 || x > view.right + m + 200) continue;
      if (y < view.top - m || y - s.spriteHeight > view.bottom + m) continue;
      final e = _take(n++)
        ..y = y
        ..sprite = s
        ..obstacle = -1;
      _order.add(e);
    }
    final field = game.obstacles;
    if (field != null) {
      final items = field.items;
      for (var i = 0; i < items.length; i++) {
        final o = items[i];
        if (!o.alive) continue;
        if (o.x + o.hw + 80 < view.left || o.x - o.hw - 80 > view.right) continue;
        if (o.y + o.hh < view.top - m || o.y - o.hh - o.height - 140 > view.bottom + m) continue;
        final e = _take(n++)
          ..y = o.depthY
          ..sprite = null
          ..obstacle = i;
        _order.add(e);
      }
    }
    _order.sort((a, b) => a.y.compareTo(b.y));
    for (final e in _order) {
      final s = e.sprite;
      if (s != null) {
        s.paintSprite(canvas);
      } else {
        field!.paintObstacle(canvas, field.items[e.obstacle]);
      }
    }
  }
}
