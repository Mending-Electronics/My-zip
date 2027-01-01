import 'dart:math' as math;

import 'board.dart';

/// Outcome of a board solvability check.
enum SolveStatus {
  /// At least one valid simultaneous routing was found.
  solvable,

  /// The search space was fully explored: no valid routing exists.
  unsolvable,

  /// The node budget was exhausted before a conclusion could be reached.
  /// Callers must NOT treat this as proof of impossibility.
  unknown,
}

/// Result of [solveBoardCells].
class SolveResult {
  final SolveStatus status;

  /// Letter index → ordered cell indices forming a valid path (>= 6 cells).
  /// Only populated when [status] is [SolveStatus.solvable].
  final Map<int, List<int>> paths;

  const SolveResult(this.status, [this.paths = const {}]);

  bool get isSolvable => status == SolveStatus.solvable;
}

/// A connector is either a pair of pieces of the same letter that must be
/// joined, or a lone piece (orphan) that must reach some empty cell where
/// its partner could later be placed.
class _Connector {
  final int id;
  final int letter;

  /// Pair mode: fixed [goal]. Orphan mode: [goal] is -1 (any empty cell).
  final int start;
  final int goal;

  const _Connector({
    required this.id,
    required this.letter,
    required this.start,
    required this.goal,
  });
}

class _BudgetExceeded implements Exception {
  const _BudgetExceeded();
}

/// Minimum number of cells a valid path must cover, endpoints included.
const int kMinPathLength = 6;

/// Maximum candidate paths enumerated per connector per search node.
/// Kept low: backtracking multiplies candidates across connectors.
const int kMaxCandidates = 6;

/// Default node budget for the DFS path enumeration.
const int kDefaultBudget = 400000;

List<_Connector> _buildConnectors(ColorLinkBoard board) {
  final connectors = <_Connector>[];
  var id = 0;
  for (var letter = 0; letter < ColorLinkBoard.letterCount; letter++) {
    final pieces = board.piecesOf(letter);
    if (pieces.length == 2) {
      connectors.add(
        _Connector(
          id: id++,
          letter: letter,
          start: board.cellIndex(pieces[0].row, pieces[0].col),
          goal: board.cellIndex(pieces[1].row, pieces[1].col),
        ),
      );
    } else if (pieces.length == 1) {
      connectors.add(
        _Connector(
          id: id++,
          letter: letter,
          start: board.cellIndex(pieces[0].row, pieces[0].col),
          // Orphan: goal -1 means "any empty cell".
          goal: -1,
        ),
      );
    }
  }
  // Most constrained first: pairs ordered by Manhattan distance, then
  // orphans (they have the largest candidate space).
  connectors.sort((a, b) {
    final aPair = a.goal >= 0 ? 0 : 1;
    final bPair = b.goal >= 0 ? 0 : 1;
    if (aPair != bPair) return aPair - bPair;
    if (aPair == 0) {
      return board
          .manhattan(a.start, a.goal)
          .compareTo(board.manhattan(b.start, b.goal));
    }
    return 0;
  });
  return connectors;
}

/// Depth-first enumeration of simple paths of at least [kMinPathLength]
/// cells between [start] and [goal] (or any empty cell when [goal] == -1),
/// avoiding every cell in [blocked].
class _PathEnumerator {
  final ColorLinkBoard board;
  final List<bool> blocked;
  final math.Random random;
  final List<List<int>> results = [];
  int budget;

  /// BFS distance to the goal cell over unblocked cells (pair connectors
  /// only). -1 = unreachable. Used to prune dead branches early.
  List<int>? _distToGoal;

  _PathEnumerator({
    required this.board,
    required this.blocked,
    required this.random,
    required this.budget,
  });

  List<List<int>> enumerate(
    int start,
    int goal, {
    int maxResults = kMaxCandidates,
  }) {
    _distToGoal = null;
    if (goal >= 0) {
      _distToGoal = _bfsDistances(goal, start);
      if (_distToGoal![start] < 0) return results; // goal unreachable
    }
    final onPath = List<bool>.filled(board.cells.length, false);
    final path = <int>[start];
    onPath[start] = true;
    _dfs(start, goal, path, onPath, maxResults);
    return results;
  }

  /// BFS distances to [goal]. Both [goal] and [start] are piece cells
  /// (blocked for path purposes) but must be traversable for the distance
  /// field, otherwise the start would always measure unreachable.
  List<int> _bfsDistances(int goal, int start) {
    final dist = List<int>.filled(board.cells.length, -1);
    final queue = <int>[goal];
    dist[goal] = 0;
    for (var head = 0; head < queue.length; head++) {
      final current = queue[head];
      for (final next in board.neighbours(current)) {
        if (dist[next] >= 0) continue;
        if (blocked[next] && next != goal && next != start) continue;
        dist[next] = dist[current] + 1;
        queue.add(next);
      }
    }
    return dist;
  }

  void _dfs(
    int current,
    int goal,
    List<int> path,
    List<bool> onPath,
    int maxResults,
  ) {
    if (results.length >= maxResults || budget <= 0) return;
    budget--;

    // Reached the goal: record if long enough, then stop this branch —
    // a valid path must END on the goal cell.
    if (goal >= 0 && current == goal) {
      if (path.length >= kMinPathLength) {
        results.add(List<int>.of(path));
      }
      return;
    }

    // Orphan connector: any cell at depth >= min length is a valid target.
    if (goal < 0 && path.length >= kMinPathLength) {
      results.add(List<int>.of(path));
      // Do not extend further: the endpoint must stay empty for the partner.
      return;
    }

    final neighbours = board.neighbours(current);
    neighbours.shuffle(random);
    // Prefer neighbours closer to the goal; unreachable ones are pruned.
    // Random tie-break keeps candidate diversity (List.sort is unstable).
    if (_distToGoal != null) {
      final tie = <int, int>{
        for (final n in neighbours) n: random.nextInt(1 << 30),
      };
      neighbours.sort((a, b) {
        final byDist = _distToGoal![a].compareTo(_distToGoal![b]);
        return byDist != 0 ? byDist : tie[a]!.compareTo(tie[b]!);
      });
    }
    for (final next in neighbours) {
      if (results.length >= maxResults || budget <= 0) return;
      // Blocked cells are unreachable; the goal cell itself is allowed even
      // though it holds a piece (it is this connector's own endpoint).
      if (blocked[next] && next != goal) continue;
      if (_distToGoal != null && _distToGoal![next] < 0) continue;
      if (onPath[next]) continue;
      // For pair connectors, stepping onto the goal is only allowed as the
      // final cell — handled above since we return right after recording.
      path.add(next);
      onPath[next] = true;
      _dfs(next, goal, path, onPath, maxResults);
      onPath[next] = false;
      path.removeLast();
    }
  }
}

/// Cells consumed by a path that other connectors must avoid. Piece cells
/// are already blocked; for pairs we mark intermediate cells, for orphans we
/// also mark the free endpoint (reserved for the future partner piece).
List<int> _consumedCells(List<int> path, int start, int goal, int size) {
  final consumed = <int>[];
  for (final cell in path) {
    if (cell == start) continue;
    if (goal >= 0 && cell == goal) continue;
    consumed.add(cell);
  }
  return consumed;
}

/// Solves [board]: returns [SolveResult.solvable] with the routing when every
/// connector can be satisfied simultaneously, [SolveStatus.unsolvable] when
/// the search space is exhausted, or [SolveStatus.unknown] when [budget]
/// runs out first.
SolveResult solveBoardCells(
  List<int> cells,
  int size, {
  int budget = kDefaultBudget,
  math.Random? random,
  int maxCandidates = kMaxCandidates,
}) {
  final board = ColorLinkBoard.fromCells(size, cells);
  final connectors = _buildConnectors(board);
  if (connectors.isEmpty) return const SolveResult(SolveStatus.solvable);

  final rng = random ?? math.Random();
  // Cells occupied by pieces can never be crossed.
  final baseBlocked = List<bool>.filled(size * size, false);
  for (var i = 0; i < cells.length; i++) {
    if (cells[i] != -1) baseBlocked[i] = true;
  }
  final used = List<bool>.filled(size * size, false);

  final sharedBudget = _BudgetBox(budget);
  final paths = <int, List<int>>{};

  bool search(int index) {
    if (index == connectors.length) return true;
    if (sharedBudget.remaining <= 0) throw const _BudgetExceeded();

    final connector = connectors[index];
    final blocked = List<bool>.of(baseBlocked);
    for (var i = 0; i < used.length; i++) {
      if (used[i]) blocked[i] = true;
    }

    // Gather up to [maxCandidates] distinct paths. Each search stops at the
    // first path found (cheap with the BFS-guided DFS); repeating with fresh
    // shuffles yields diversity far cheaper than enumerating K paths in one
    // deep search.
    final candidates = <List<int>>[];
    final seen = <String>{};
    final maxAttempts = maxCandidates * 4;
    for (
      var attempt = 0;
      attempt < maxAttempts &&
          candidates.length < maxCandidates &&
          sharedBudget.remaining > 0;
      attempt++
    ) {
      final enumerator = _PathEnumerator(
        board: board,
        blocked: blocked,
        random: rng,
        budget: sharedBudget.remaining,
      );
      final found = enumerator.enumerate(
        connector.start,
        connector.goal,
        maxResults: 1,
      );
      sharedBudget.remaining = enumerator.budget;
      if (found.isEmpty) break;
      final key = found[0].join(',');
      if (seen.add(key)) candidates.add(found[0]);
    }

    // Shuffle for variety between equally-valid routings.
    candidates.shuffle(rng);
    for (final candidate in candidates) {
      final consumed = _consumedCells(
        candidate,
        connector.start,
        connector.goal,
        size,
      );
      for (final cell in consumed) {
        used[cell] = true;
      }
      paths[connector.letter] = candidate;
      if (search(index + 1)) return true;
      paths.remove(connector.letter);
      for (final cell in consumed) {
        used[cell] = false;
      }
    }
    return false;
  }

  try {
    if (search(0)) {
      return SolveResult(SolveStatus.solvable, Map.of(paths));
    }
    return const SolveResult(SolveStatus.unsolvable);
  } on _BudgetExceeded {
    return const SolveResult(SolveStatus.unknown);
  }
}

class _BudgetBox {
  int remaining;
  _BudgetBox(this.remaining);
}

/// Convenience wrapper returning only the boolean-ish status.
SolveStatus checkBoard(
  List<int> cells,
  int size, {
  int budget = kDefaultBudget,
}) {
  return solveBoardCells(cells, size, budget: budget).status;
}

/// Isolate entry point: keeps the UI thread free while the solver runs.
/// Args: `{'cells': List<int>, 'size': int, 'budget': int?}`
SolveResult solveBoardInIsolate(Map<String, Object?> args) {
  return solveBoardCells(
    args['cells']! as List<int>,
    args['size']! as int,
    budget: (args['budget'] as int?) ?? kDefaultBudget,
    random: math.Random(42),
  );
}
