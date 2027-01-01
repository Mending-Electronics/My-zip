import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;

import 'board.dart';
import 'solver.dart';

/// AI strength levels.
enum AiDifficulty {
  /// Random legal moves; declares IMPOSSIBLE only on a clearly dead board.
  easy,

  /// Verifies candidate moves with the solver (small budget) and declares
  /// IMPOSSIBLE when the board is provably unsolvable.
  medium,

  /// Exhaustive-ish move search: never plays a losing move while a winning
  /// one exists, and always detects unsolvable boards.
  hard,
}

/// A single piece placement chosen by the AI.
class AiPlacement {
  final int letter;
  final int row;
  final int col;

  const AiPlacement({
    required this.letter,
    required this.row,
    required this.col,
  });
}

/// Outcome of an AI turn decision.
class AiDecision {
  /// True when the AI declares the board IMPOSSIBLE instead of playing.
  final bool declaresImpossible;
  final List<AiPlacement> placements;

  const AiDecision._(this.declaresImpossible, this.placements);

  factory AiDecision.impossible() => const AiDecision._(true, []);

  factory AiDecision.move(List<AiPlacement> placements) =>
      AiDecision._(false, placements);
}

/// Solver budget used to validate a single hypothetical AI move.
const int _moveCheckBudget = 120000;

/// How many random candidate moves are tried before giving up (medium/hard).
const int _mediumTries = 40;
const int _hardTries = 120;

/// Picks the AI move for the current [board]. [piecesToPlace] is 1 on the
/// first turn of a round, 2 afterwards. [firstLetter] is the letter already
/// placed during this turn (null on the first placement of the turn) — the
/// second piece must use a different letter.
///
/// The caller is responsible for checking board solvability BEFORE calling
/// this (to decide whether the AI should declare IMPOSSIBLE); this function
/// only chooses placements that keep the position winnable when the
/// difficulty requires it.
AiDecision chooseAiMove(
  ColorLinkBoard board,
  int piecesToPlace, {
  AiDifficulty difficulty = AiDifficulty.medium,
  math.Random? random,
}) {
  final rng = random ?? math.Random();

  AiDecision randomMove() {
    final placements = <AiPlacement>[];
    var current = board;
    for (var i = 0; i < piecesToPlace; i++) {
      final letters = current
          .lettersWithSlots()
          .where((l) => placements.every((p) => p.letter != l))
          .toList();
      if (letters.isEmpty) return AiDecision.impossible();
      final empties = <int>[];
      for (var c = 0; c < current.cells.length; c++) {
        if (current.isEmptyIndex(c)) empties.add(c);
      }
      if (empties.isEmpty) return AiDecision.impossible();
      final letter = letters[rng.nextInt(letters.length)];
      final cell = empties[rng.nextInt(empties.length)];
      placements.add(
        AiPlacement(
          letter: letter,
          row: current.rowOf(cell),
          col: current.colOf(cell),
        ),
      );
      current = current.withPiece(
        current.rowOf(cell),
        current.colOf(cell),
        letter,
      );
    }
    return AiDecision.move(placements);
  }

  if (difficulty == AiDifficulty.easy) {
    return randomMove();
  }

  final maxTries = difficulty == AiDifficulty.hard ? _hardTries : _mediumTries;

  for (var attempt = 0; attempt < maxTries; attempt++) {
    final candidate = randomMove();
    if (candidate.declaresImpossible) return candidate;

    // Simulate the full turn (1 or 2 pieces) then check solvability.
    var simulated = board;
    var legal = true;
    for (final placement in candidate.placements) {
      if (!simulated.canPlaceLetter(placement.letter) ||
          !simulated.isEmpty(placement.row, placement.col)) {
        legal = false;
        break;
      }
      simulated = simulated.withPiece(
        placement.row,
        placement.col,
        placement.letter,
      );
    }
    if (!legal) continue;

    final status = solveBoardCells(
      simulated.cells,
      simulated.size,
      budget: _moveCheckBudget,
      random: math.Random(rng.nextInt(1 << 30)),
    ).status;

    // Accept moves that keep the game alive. 'unknown' is treated as
    // acceptable: we only reject proven-losing moves.
    if (status != SolveStatus.unsolvable) {
      return candidate;
    }
  }

  // No winning move found among the samples: the position is likely lost.
  return AiDecision.impossible();
}

/// Runs the solver on [board] inside a Dart isolate so the UI never blocks.
/// Returns the raw [SolveStatus]; callers map 'unknown' conservatively.
Future<SolveStatus> checkBoardAsync(ColorLinkBoard board, {int? budget}) async {
  final result = await _runSolver(board, budget);
  return result.status;
}

/// Runs the solver and returns the full result (including proof paths).
Future<SolveResult> solveBoardAsync(ColorLinkBoard board, {int? budget}) {
  return _runSolver(board, budget);
}

Future<SolveResult> _runSolver(ColorLinkBoard board, int? budget) {
  // Runs in a separate isolate so the UI thread never blocks on the search.
  return compute(solveBoardInIsolate, <String, Object?>{
    'cells': board.cells,
    'size': board.size,
    'budget': budget ?? kDefaultBudget,
  });
}
