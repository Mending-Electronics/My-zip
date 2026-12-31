import '../models/game_models.dart';

/// Rules of the LinkedIn Zip game: the path must visit every cell of the
/// grid exactly once, pass through the numbered dots strictly in order,
/// never cross a wall, and end on the highest number.
class ZipPathValidator {
  const ZipPathValidator._();

  static bool canAppend(Level level, List<Point> path, Point next) {
    final dotsByCell = _dotsByCell(level);
    final expectedCheckpoint = _nextCheckpoint(level, path, dotsByCell);
    if (dotsByCell == null || expectedCheckpoint == null || path.isEmpty) {
      return false;
    }

    if (!_isInside(level, next)) return false;
    final previous = path.last;
    if ((previous.row - next.row).abs() + (previous.col - next.col).abs() !=
        1) {
      return false;
    }
    if (path.any((point) => point.row == next.row && point.col == next.col)) {
      return false;
    }
    if (level.hasWallBetween(previous, next)) {
      return false;
    }

    final checkpoint = dotsByCell[next.row * level.size + next.col];
    if (checkpoint == null) return true;
    if (checkpoint != expectedCheckpoint) return false;
    if (checkpoint == level.dots.length &&
        path.length != level.size * level.size - 1) {
      return false;
    }
    return true;
  }

  static bool isSolved(Level level, List<Point> path) {
    final dotsByCell = _dotsByCell(level);
    if (dotsByCell == null ||
        path.length != level.size * level.size ||
        !_isValidPath(level, path, dotsByCell)) {
      return false;
    }

    final last = path.last;
    return dotsByCell[last.row * level.size + last.col] == level.dots.length;
  }

  static int? nextCheckpointNumber(Level level, List<Point> path) {
    final dotsByCell = _dotsByCell(level);
    if (dotsByCell == null) return null;
    return _nextCheckpoint(level, path, dotsByCell);
  }

  static Map<int, int>? _dotsByCell(Level level) {
    if (level.size < 1 || level.dots.isEmpty) return null;
    final result = <int, int>{};
    final numbers = <int>{};
    for (final dot in level.dots) {
      final number = dot.number;
      if (number == null ||
          number < 1 ||
          number > level.dots.length ||
          !_isInside(level, Point(dot.row, dot.col))) {
        return null;
      }
      final cell = dot.row * level.size + dot.col;
      if (result.containsKey(cell) || !numbers.add(number)) return null;
      result[cell] = number;
    }
    if (numbers.length != level.dots.length) return null;
    return result;
  }

  static int? _nextCheckpoint(
    Level level,
    List<Point> path,
    Map<int, int>? dotsByCell,
  ) {
    if (dotsByCell == null || !_isValidPath(level, path, dotsByCell)) {
      return null;
    }
    var expected = 1;
    for (final point in path) {
      final checkpoint = dotsByCell[point.row * level.size + point.col];
      if (checkpoint != null) expected++;
    }
    return expected;
  }

  static bool _isValidPath(
    Level level,
    List<Point> path,
    Map<int, int> dotsByCell,
  ) {
    if (path.isEmpty) return false;
    final first = path.first;
    if (!_isInside(level, first) ||
        dotsByCell[first.row * level.size + first.col] != 1) {
      return false;
    }

    final visited = <int>{};
    var expectedCheckpoint = 1;
    for (var index = 0; index < path.length; index++) {
      final point = path[index];
      if (!_isInside(level, point)) return false;
      final cell = point.row * level.size + point.col;
      if (!visited.add(cell)) return false;

      if (index > 0) {
        final previous = path[index - 1];
        final distance =
            (point.row - previous.row).abs() + (point.col - previous.col).abs();
        if (distance != 1) return false;
        if (level.hasWallBetween(previous, point)) return false;
      }

      final checkpoint = dotsByCell[cell];
      if (checkpoint != null) {
        if (checkpoint != expectedCheckpoint) return false;
        if (checkpoint == level.dots.length && index != path.length - 1) {
          return false;
        }
        expectedCheckpoint++;
      }
    }
    return true;
  }

  static bool _isInside(Level level, Point point) =>
      point.row >= 0 &&
      point.row < level.size &&
      point.col >= 0 &&
      point.col < level.size;
}
