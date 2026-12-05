import '../../core/config/game_config.dart';
import '../components/enemies/hostile.dart';

/// Uniform spatial hash for hostiles, rebuilt once per frame.
///
/// Rebuilding is O(n) and avoids bookkeeping bugs from incremental updates;
/// queries are O(k) in the number of nearby enemies, which keeps auto-aim,
/// projectile collision and separation cheap with large crowds.
class SpatialGrid {
  SpatialGrid()
      : _cols = (WorldConfig.width / WorldConfig.spatialCell).ceil() + 1,
        _rows = (WorldConfig.height / WorldConfig.spatialCell).ceil() + 1 {
    _cells = List.generate(_cols * _rows, (_) => <Hostile>[], growable: false);
  }

  final int _cols;
  final int _rows;
  late final List<List<Hostile>> _cells;
  final List<int> _used = [];

  /// Reused result buffer for [query]. Callers must not hold on to it.
  final List<Hostile> results = [];

  static const double _inv = 1 / WorldConfig.spatialCell;

  int _cx(double x) => (x * _inv).floor().clamp(0, _cols - 1);
  int _cy(double y) => (y * _inv).floor().clamp(0, _rows - 1);

  void rebuild(List<Hostile> hostiles) {
    for (final i in _used) {
      _cells[i].clear();
    }
    _used.clear();
    for (final h in hostiles) {
      if (h.dead) continue;
      final idx = _cy(h.position.y) * _cols + _cx(h.position.x);
      final cell = _cells[idx];
      if (cell.isEmpty) _used.add(idx);
      cell.add(h);
    }
  }

  /// Fills [results] with live hostiles whose bodies may intersect the
  /// circle (x, y, r). Exact distance checks are up to the caller.
  List<Hostile> query(double x, double y, double r) {
    results.clear();
    // Pad by max body radius so large enemies on cell borders are found.
    const pad = 48.0;
    final x0 = _cx(x - r - pad), x1 = _cx(x + r + pad);
    final y0 = _cy(y - r - pad), y1 = _cy(y + r + pad);
    for (var cy = y0; cy <= y1; cy++) {
      final row = cy * _cols;
      for (var cx = x0; cx <= x1; cx++) {
        final cell = _cells[row + cx];
        if (cell.isNotEmpty) results.addAll(cell);
      }
    }
    return results;
  }
}
