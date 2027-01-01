import 'package:flutter_test/flutter_test.dart';
import 'package:my_zip/color_link/domain/board.dart';
import 'package:my_zip/color_link/domain/solver.dart';

void main() {
  group('ColorLinkBoard', () {
    test('tracks pieces per letter and remaining slots', () {
      final board = ColorLinkBoard.empty(10);
      expect(board.placedCount, 0);
      expect(board.canPlaceLetter(0), isTrue);

      var next = board.withPiece(0, 0, 0);
      next = next.withPiece(5, 5, 0);
      expect(next.countOf(0), 2);
      expect(next.canPlaceLetter(0), isFalse);
      expect(next.placedCount, 2);
      expect(next.piecesOf(0), hasLength(2));
    });
  });

  group('solveBoardCells', () {
    test('empty board is trivially solvable', () {
      final result = solveBoardCells(
        ColorLinkBoard.empty(10).cells,
        10,
        budget: 50000,
      );
      expect(result.status, SolveStatus.solvable);
      expect(result.paths, isEmpty);
    });

    test('distant pair is solvable with a path of at least 6 cells', () {
      final cells = List<int>.filled(100, -1);
      cells[0] = 0; // A at (0,0)
      cells[99] = 0; // A at (9,9)
      final result = solveBoardCells(cells, 10, budget: 200000);
      expect(result.status, SolveStatus.solvable);
      final path = result.paths[0]!;
      expect(path.length, greaterThanOrEqualTo(kMinPathLength));
      expect(path.first, 0);
      expect(path.last, 99);
    });

    test('adjacent pair can still detour to reach 6 cells', () {
      final cells = List<int>.filled(36, -1);
      cells[0] = 0; // A at (0,0)
      cells[1] = 0; // A at (0,1)
      final result = solveBoardCells(cells, 6, budget: 200000);
      expect(result.status, SolveStatus.solvable);
      expect(result.paths[0]!.length, greaterThanOrEqualTo(kMinPathLength));
    });

    test('pair on a tiny grid cannot reach 6 cells', () {
      // 2x2 grid: longest possible path is 4 cells < 6.
      final cells = [0, -1, -1, 0];
      final result = solveBoardCells(cells, 2, budget: 50000);
      expect(result.status, SolveStatus.unsolvable);
    });

    test('orphan piece reaches an empty cell with a 6+ path', () {
      final cells = List<int>.filled(100, -1);
      cells[0] = 3; // lone D at (0,0)
      final result = solveBoardCells(cells, 10, budget: 200000);
      expect(result.status, SolveStatus.solvable);
      final path = result.paths[3]!;
      expect(path.length, greaterThanOrEqualTo(kMinPathLength));
      expect(path.first, 0);
      // Endpoint must be an empty cell (reserved for the future partner).
      expect(cells[path.last], -1);
    });

    test('two crossing pairs still find disjoint routes when space allows', () {
      final cells = List<int>.filled(100, -1);
      // A pair on the left column, B pair on the right column.
      cells[0] = 0;
      cells[90] = 0; // (9,0)
      cells[9] = 1;
      cells[99] = 1; // (9,9)
      final result = solveBoardCells(cells, 10, budget: 300000);
      expect(result.status, SolveStatus.solvable);
      final a = result.paths[0]!;
      final b = result.paths[1]!;
      // Paths must not share any cell.
      expect(a.toSet().intersection(b.toSet()), isEmpty);
    });
  });
}
