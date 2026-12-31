class CellData {
  final int row;
  final int col;
  final int? number;

  const CellData({required this.row, required this.col, required this.number});
}

class Level {
  static const int wallUp = 1;
  static const int wallRight = 2;
  static const int wallDown = 4;
  static const int wallLeft = 8;

  final int number;
  final int size;
  final List<CellData> dots;

  /// Bitmask per cell (index = row * size + col) marking blocked edges.
  /// Internal walls are stored canonically: [wallRight] on the left cell,
  /// [wallDown] on the upper cell.
  final List<int> walls;

  Level({
    required this.number,
    required this.size,
    required List<CellData> dots,
    List<int> walls = const [],
  }) : dots = List.unmodifiable(dots),
       walls = List.unmodifiable(
         walls.length == size * size ? walls : List.filled(size * size, 0),
       );

  bool hasWallBetween(Point a, Point b) {
    final rowDistance = (b.row - a.row).abs();
    final colDistance = (b.col - a.col).abs();
    if (rowDistance + colDistance != 1) return false;

    if (rowDistance == 0) {
      final left = b.col < a.col ? b : a;
      return walls[left.row * size + left.col] & wallRight != 0;
    }
    final top = b.row < a.row ? b : a;
    return walls[top.row * size + top.col] & wallDown != 0;
  }
}

class Point {
  final int row;
  final int col;

  const Point(this.row, this.col);
}
