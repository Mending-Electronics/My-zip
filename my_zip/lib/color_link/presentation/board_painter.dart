import 'package:material_ui/material_ui.dart';

import '../domain/board.dart';

/// Distinct, vivid colors for the 14 letters (A-N).
const List<Color> kLinkColors = [
  Color(0xFFE74C3C), // A red
  Color(0xFFE67E22), // B orange
  Color(0xFFF1C40F), // C yellow
  Color(0xFF2ECC71), // D green
  Color(0xFF1ABC9C), // E teal
  Color(0xFF3498DB), // F blue
  Color(0xFF9B59B6), // G purple
  Color(0xFFE91E63), // H pink
  Color(0xFF8BC34A), // I lime
  Color(0xFFFF9800), // J amber
  Color(0xFF00BCD4), // K cyan
  Color(0xFF795548), // L brown
  Color(0xFF607D8B), // M blue-grey
  Color(0xFFCDDC39), // N lime-dark
];

/// Paints the Color Link board: grid, pieces and proof/solution paths.
class ColorLinkBoardPainter extends CustomPainter {
  final int sizeGrid;
  final List<int> cells;

  /// Letter → ordered cell indices to draw as colored paths.
  final Map<int, List<int>> paths;

  /// In-progress drag path (proof mode), drawn semi-transparent.
  final List<int> livePath;
  final int? liveLetter;

  const ColorLinkBoardPainter({
    required this.sizeGrid,
    required this.cells,
    this.paths = const {},
    this.livePath = const [],
    this.liveLetter,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / sizeGrid;
    _drawGrid(canvas, size, cellSize);
    _drawPaths(canvas, cellSize);
    _drawPieces(canvas, cellSize);
  }

  void _drawGrid(Canvas canvas, Size size, double cellSize) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i <= sizeGrid; i++) {
      final offset = i * cellSize;
      canvas.drawLine(
        Offset(offset, 0),
        Offset(offset, size.height),
        gridPaint,
      );
      canvas.drawLine(Offset(0, offset), Offset(size.width, offset), gridPaint);
    }
  }

  Offset _center(int index, double cellSize) {
    final row = index ~/ sizeGrid;
    final col = index % sizeGrid;
    return Offset((col + 0.5) * cellSize, (row + 0.5) * cellSize);
  }

  void _drawPath(Canvas canvas, List<int> path, Color color, double cellSize) {
    if (path.length < 2) return;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = cellSize * 0.32
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final points = path.map((i) => _center(i, cellSize)).toList();
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(line, paint);
  }

  void _drawPaths(Canvas canvas, double cellSize) {
    for (final entry in paths.entries) {
      _drawPath(canvas, entry.value, kLinkColors[entry.key], cellSize);
    }
    if (livePath.isNotEmpty && liveLetter != null) {
      _drawPath(
        canvas,
        livePath,
        kLinkColors[liveLetter!].withValues(alpha: 0.45),
        cellSize,
      );
    }
  }

  void _drawPieces(Canvas canvas, double cellSize) {
    final margin = cellSize * 0.08;
    final radius = Radius.circular(cellSize * 0.18);
    for (var i = 0; i < cells.length; i++) {
      final letter = cells[i];
      if (letter < 0) continue;
      final row = i ~/ sizeGrid;
      final col = i % sizeGrid;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          col * cellSize + margin,
          row * cellSize + margin,
          cellSize - margin * 2,
          cellSize - margin * 2,
        ),
        radius,
      );
      canvas.drawRRect(rect, Paint()..color = kLinkColors[letter]);
      canvas.drawRRect(
        rect,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      _drawLetter(canvas, letter, _center(i, cellSize), cellSize);
    }
  }

  void _drawLetter(Canvas canvas, int letter, Offset center, double cellSize) {
    final label = ColorLinkBoard.letterLabel(letter);
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.white,
          fontSize: cellSize * 0.42,
          fontWeight: FontWeight.w800,
          fontFamily: 'Fredoka',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant ColorLinkBoardPainter oldDelegate) {
    return oldDelegate.sizeGrid != sizeGrid ||
        oldDelegate.cells != cells ||
        oldDelegate.paths != paths ||
        oldDelegate.livePath != livePath ||
        oldDelegate.liveLetter != liveLetter;
  }
}
