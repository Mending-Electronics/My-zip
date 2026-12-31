import 'dart:math';

import '../models/game_models.dart';

class LevelGenerator {
  const LevelGenerator._();

  /// LinkedIn Zip rules: grids stay small (max 6x6) and checkpoints never
  /// exceed 10.
  static int _gridSize(int levelNumber) => min(6, 4 + ((levelNumber - 1) ~/ 4));

  static final Map<int, List<Point>> _routeCache = {};

  /// Returns a Hamiltonian route (every cell exactly once) used to place
  /// checkpoints and to guarantee the level stays solvable. The route is
  /// deterministic per level but varies in shape from one level to another.
  static List<Point> referenceRoute(int levelNumber) {
    return _routeCache.putIfAbsent(levelNumber, () {
      final size = _gridSize(levelNumber);
      final random = Random(levelNumber * 31 + 7);
      return _hamiltonianPath(size, random) ?? _snakePath(size);
    });
  }

  static Level generate(int levelNumber) {
    if (levelNumber < 1) {
      throw ArgumentError.value(levelNumber, 'levelNumber', 'Must be positive');
    }

    final size = _gridSize(levelNumber);
    final path = referenceRoute(levelNumber);

    final cellCount = size * size;
    final finishIndex = cellCount - 1;
    final dotCount = min(finishIndex + 1, min(3 + (levelNumber ~/ 2), 10));
    final random = Random(levelNumber);
    final checkpoints = <int>{0, finishIndex};
    while (checkpoints.length < dotCount) {
      checkpoints.add(1 + random.nextInt(finishIndex - 1));
    }

    final orderedCheckpoints = checkpoints.toList()..sort();
    final dots = <CellData>[
      for (var index = 0; index < orderedCheckpoints.length; index++)
        CellData(
          row: path[orderedCheckpoints[index]].row,
          col: path[orderedCheckpoints[index]].col,
          number: index + 1,
        ),
    ];

    return Level(
      number: levelNumber,
      size: size,
      dots: dots,
      walls: _generateWalls(path, size, cellCount, levelNumber, random),
    );
  }

  static List<Point> _snakePath(int size) {
    final path = <Point>[];
    for (var row = 0; row < size; row++) {
      final columns = row.isEven
          ? List<int>.generate(size, (index) => index)
          : List<int>.generate(size, (index) => size - index - 1);
      for (final col in columns) {
        path.add(Point(row, col));
      }
    }
    return path;
  }

  /// Randomized depth-first search with the Warnsdorff heuristic (prefer the
  /// neighbour with the fewest free exits) and a bounded number of visited
  /// nodes per attempt. Falls back to [null] when no route is found quickly.
  static List<Point>? _hamiltonianPath(int size, Random random) {
    const directions = [(1, 0), (-1, 0), (0, 1), (0, -1)];
    final total = size * size;

    for (var attempt = 0; attempt < 6; attempt++) {
      final start = random.nextInt(total);
      final visited = List<bool>.filled(total, false);
      final path = <Point>[];
      final budget = _SearchBudget(80000);
      if (_extendPath(
        path,
        visited,
        start,
        size,
        total,
        directions,
        random,
        budget,
      )) {
        return path;
      }
    }
    return null;
  }

  static bool _extendPath(
    List<Point> path,
    List<bool> visited,
    int cell,
    int size,
    int total,
    List<(int, int)> directions,
    Random random,
    _SearchBudget budget,
  ) {
    final row = cell ~/ size;
    final col = cell % size;
    path.add(Point(row, col));
    visited[cell] = true;

    var solved = path.length == total;
    if (!solved && budget.take()) {
      final moves = <({int free, int next})>[];
      for (final (dr, dc) in directions) {
        final nextRow = row + dr;
        final nextCol = col + dc;
        if (nextRow < 0 || nextRow >= size || nextCol < 0 || nextCol >= size) {
          continue;
        }
        final next = nextRow * size + nextCol;
        if (visited[next]) continue;

        var free = 0;
        for (final (er, ec) in directions) {
          final aroundRow = nextRow + er;
          final aroundCol = nextCol + ec;
          if (aroundRow >= 0 &&
              aroundRow < size &&
              aroundCol >= 0 &&
              aroundCol < size &&
              !visited[aroundRow * size + aroundCol]) {
            free++;
          }
        }
        moves.add((free: free, next: next));
      }
      moves.shuffle(random);
      moves.sort((a, b) => a.free.compareTo(b.free));

      for (final move in moves) {
        if (_extendPath(
          path,
          visited,
          move.next,
          size,
          total,
          directions,
          random,
          budget,
        )) {
          solved = true;
          break;
        }
        if (budget.remaining <= 0) break;
      }
    }

    if (!solved) {
      visited[cell] = false;
      path.removeLast();
    }
    return solved;
  }

  /// Places walls only on grid edges that are not part of the reference
  /// route, so the route always remains a valid solution.
  static List<int> _generateWalls(
    List<Point> route,
    int size,
    int cellCount,
    int levelNumber,
    Random random,
  ) {
    int cellIndex(Point point) => point.row * size + point.col;
    int edgeKey(int a, int b) => a < b ? a * cellCount + b : b * cellCount + a;

    final routeEdges = <int>{
      for (var index = 1; index < route.length; index++)
        edgeKey(cellIndex(route[index - 1]), cellIndex(route[index])),
    };

    final candidates = <({int key, int cell, int bit})>[];
    for (var row = 0; row < size; row++) {
      for (var col = 0; col < size; col++) {
        final index = row * size + col;
        if (col + 1 < size) {
          candidates.add((
            key: edgeKey(index, index + 1),
            cell: index,
            bit: Level.wallRight,
          ));
        }
        if (row + 1 < size) {
          candidates.add((
            key: edgeKey(index, index + size),
            cell: index,
            bit: Level.wallDown,
          ));
        }
      }
    }
    candidates.removeWhere((edge) => routeEdges.contains(edge.key));
    candidates.shuffle(random);

    final wallCount = min(
      candidates.length ~/ 2,
      min(candidates.length, (levelNumber * size) ~/ 6),
    );
    final walls = List<int>.filled(cellCount, 0);
    for (var index = 0; index < wallCount; index++) {
      walls[candidates[index].cell] |= candidates[index].bit;
    }
    return walls;
  }
}

class _SearchBudget {
  _SearchBudget(this.remaining);

  int remaining;

  bool take() => remaining-- > 0;
}
