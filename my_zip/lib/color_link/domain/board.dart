import 'dart:math' as math;

/// A single piece on the Color Link board.
class ColorLinkPiece {
  /// Letter index, 0 ('A') to 13 ('N').
  final int letter;
  final int row;
  final int col;

  const ColorLinkPiece({
    required this.letter,
    required this.row,
    required this.col,
  });
}

/// Immutable snapshot of the Color Link grid.
///
/// [cells] has length `size * size`; each entry is `-1` for an empty cell or
/// the letter index (0-13) of the piece occupying it. A letter may appear at
/// most twice (its pair).
class ColorLinkBoard {
  static const int letterCount = 14;
  static const int totalPieces = letterCount * 2;

  final int size;
  final List<int> cells;

  const ColorLinkBoard._(this.size, this.cells);

  factory ColorLinkBoard.empty(int size) {
    return ColorLinkBoard._(size, List<int>.filled(size * size, -1));
  }

  factory ColorLinkBoard.fromCells(int size, List<int> cells) {
    assert(cells.length == size * size);
    return ColorLinkBoard._(size, List<int>.of(cells));
  }

  ColorLinkBoard copy() => ColorLinkBoard._(size, List<int>.of(cells));

  static String letterLabel(int letter) => String.fromCharCode(65 + letter);

  int cellIndex(int row, int col) => row * size + col;

  int rowOf(int index) => index ~/ size;

  int colOf(int index) => index % size;

  bool inBounds(int row, int col) =>
      row >= 0 && row < size && col >= 0 && col < size;

  int at(int row, int col) => cells[cellIndex(row, col)];

  int atIndex(int index) => cells[index];

  bool isEmpty(int row, int col) => at(row, col) == -1;

  bool isEmptyIndex(int index) => cells[index] == -1;

  /// Whether [letter] may still receive another piece (max 2 per letter).
  bool canPlaceLetter(int letter) => countOf(letter) < 2;

  int countOf(int letter) {
    var count = 0;
    for (final cell in cells) {
      if (cell == letter) count++;
    }
    return count;
  }

  /// Positions of every placed piece for [letter] (0, 1 or 2 entries).
  List<ColorLinkPiece> piecesOf(int letter) {
    final result = <ColorLinkPiece>[];
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] == letter) {
        result.add(
          ColorLinkPiece(letter: letter, row: rowOf(i), col: colOf(i)),
        );
      }
    }
    return result;
  }

  /// Places a piece, returning a new board. Caller must check validity first.
  ColorLinkBoard withPiece(int row, int col, int letter) {
    final copy = List<int>.of(cells);
    copy[cellIndex(row, col)] = letter;
    return ColorLinkBoard._(size, copy);
  }

  int get placedCount {
    var count = 0;
    for (final cell in cells) {
      if (cell != -1) count++;
    }
    return count;
  }

  bool get isFull => placedCount == size * size;

  int get emptyCount => size * size - placedCount;

  /// Letters that still have at least one piece slot available.
  List<int> lettersWithSlots() {
    final result = <int>[];
    for (var letter = 0; letter < letterCount; letter++) {
      if (canPlaceLetter(letter)) result.add(letter);
    }
    return result;
  }

  /// Remaining piece slots per letter (2 - placed), for the tray UI.
  Map<int, int> remainingByLetter() {
    final result = <int, int>{};
    for (var letter = 0; letter < letterCount; letter++) {
      result[letter] = 2 - countOf(letter);
    }
    return result;
  }

  /// Orthogonal neighbours of [index] inside the grid.
  List<int> neighbours(int index) {
    final row = rowOf(index);
    final col = colOf(index);
    final result = <int>[];
    if (row > 0) result.add(index - size);
    if (row < size - 1) result.add(index + size);
    if (col > 0) result.add(index - 1);
    if (col < size - 1) result.add(index + 1);
    return result;
  }

  /// Manhattan distance between two cell indices.
  int manhattan(int a, int b) {
    return (rowOf(a) - rowOf(b)).abs() + (colOf(a) - colOf(b)).abs();
  }

  /// Deep equality on the cell grid.
  @override
  bool operator ==(Object other) =>
      other is ColorLinkBoard &&
      other.size == size &&
      _listEquals(other.cells, cells);

  @override
  int get hashCode => Object.hash(size, Object.hashAll(cells));

  static bool _listEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Pick [count] distinct values from [values] using [random].
List<T> pickDistinct<T>(List<T> values, int count, math.Random random) {
  final pool = List<T>.of(values)..shuffle(random);
  return pool.take(math.min(count, pool.length)).toList();
}
