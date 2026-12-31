import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../models/game_models.dart';

/// Paints the ZIP board: grid lines, walls, optional debug solution path,
/// the player's drawn path, and the numbered checkpoints.
class ZipBoardPainter extends CustomPainter {
  final int sizeGrid;
  final List<CellData> dots;
  final List<Point> path;
  final List<int> walls;
  final List<Point>? solutionPath;

  ZipBoardPainter({
    required this.sizeGrid,
    required this.dots,
    required this.path,
    required this.walls,
    this.solutionPath,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = size.width / sizeGrid;
    final gridPaint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (var index = 0; index <= sizeGrid; index++) {
      canvas.drawLine(
        Offset(0, index * cellSize),
        Offset(size.width, index * cellSize),
        gridPaint,
      );
      canvas.drawLine(
        Offset(index * cellSize, 0),
        Offset(index * cellSize, size.height),
        gridPaint,
      );
    }

    final solution = solutionPath;
    if (solution != null && solution.length > 1) {
      final solutionPaint = Paint()
        ..color = zipMint
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellSize * 0.16
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final solutionLine = Path();
      solutionLine.moveTo(
        solution.first.col * cellSize + cellSize / 2,
        solution.first.row * cellSize + cellSize / 2,
      );
      for (final point in solution.skip(1)) {
        solutionLine.lineTo(
          point.col * cellSize + cellSize / 2,
          point.row * cellSize + cellSize / 2,
        );
      }
      canvas.drawPath(solutionLine, solutionPaint);
    }

    if (path.length > 1) {
      final pathPaint = Paint()
        ..color = zipLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellSize * 0.35
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final linePath = Path();
      linePath.moveTo(
        path.first.col * cellSize + cellSize / 2,
        path.first.row * cellSize + cellSize / 2,
      );
      for (final point in path.skip(1)) {
        linePath.lineTo(
          point.col * cellSize + cellSize / 2,
          point.row * cellSize + cellSize / 2,
        );
      }
      canvas.drawPath(linePath, pathPaint);
    }

    if (walls.isNotEmpty) {
      final wallPaint = Paint()
        ..color = zipLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellSize * 0.14
        ..strokeCap = StrokeCap.round;
      final inset = cellSize * 0.22;
      for (var row = 0; row < sizeGrid; row++) {
        for (var col = 0; col < sizeGrid; col++) {
          final index = row * sizeGrid + col;
          if (index >= walls.length) continue;
          final mask = walls[index];
          if (mask & Level.wallRight != 0) {
            final x = (col + 1) * cellSize;
            canvas.drawLine(
              Offset(x, row * cellSize + inset),
              Offset(x, (row + 1) * cellSize - inset),
              wallPaint,
            );
          }
          if (mask & Level.wallDown != 0) {
            final y = (row + 1) * cellSize;
            canvas.drawLine(
              Offset(col * cellSize + inset, y),
              Offset((col + 1) * cellSize - inset, y),
              wallPaint,
            );
          }
        }
      }
    }

    for (final dot in dots) {
      final center = Offset(
        dot.col * cellSize + cellSize / 2,
        dot.row * cellSize + cellSize / 2,
      );
      canvas.drawCircle(center, cellSize * 0.32, Paint()..color = zipAccent);
      final textPainter = TextPainter(
        text: TextSpan(
          text: dot.number.toString(),
          style: TextStyle(
            color: zipLight,
            fontSize: cellSize * 0.38,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(
          center.dx - textPainter.width / 2,
          center.dy - textPainter.height / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant ZipBoardPainter oldDelegate) =>
      oldDelegate.path != path ||
      oldDelegate.sizeGrid != sizeGrid ||
      oldDelegate.dots != dots ||
      oldDelegate.walls != walls ||
      oldDelegate.solutionPath != solutionPath;
}
