import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_zip/game/level_generator.dart';
import 'package:my_zip/game/path_validator.dart';
import 'package:my_zip/main.dart';
import 'package:my_zip/models/game_models.dart';
import 'package:my_zip/screens/level_times_page.dart';
import 'package:my_zip/widgets/board_painter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('LevelGenerator', () {
    test('creates increasingly large, numbered levels deterministically', () {
      final first = LevelGenerator.generate(1);
      final second = LevelGenerator.generate(2);
      final fifth = LevelGenerator.generate(5);
      final ninth = LevelGenerator.generate(9);
      final thirtieth = LevelGenerator.generate(30);

      expect(first.size, 4);
      expect(second.size, 4);
      expect(fifth.size, 5);
      expect(ninth.size, 6);
      expect(thirtieth.size, 6);
      expect(LevelGenerator.generate(30).dots.length, lessThanOrEqualTo(10));
      expect(first.dots.map((dot) => dot.number), [1, 2, 3]);
      expect(
        LevelGenerator.generate(2).dots.map((dot) => (dot.row, dot.col)),
        second.dots.map((dot) => (dot.row, dot.col)),
      );
      expect(
        second.dots.map((dot) => (dot.row, dot.col)).toList(),
        isNot(equals(first.dots.map((dot) => (dot.row, dot.col)).toList())),
      );
    });

    test('keeps each numbered checkpoint inside the grid and unique', () {
      for (var levelNumber = 1; levelNumber <= 30; levelNumber++) {
        final level = LevelGenerator.generate(levelNumber);
        final positions = level.dots.map((dot) => (dot.row, dot.col)).toList();

        expect(level.dots.length, greaterThanOrEqualTo(3));
        expect(positions.toSet(), hasLength(positions.length));
        expect(
          level.dots.map((dot) => dot.number),
          List<int>.generate(level.dots.length, (index) => index + 1),
        );
        for (final dot in level.dots) {
          expect(dot.row, inInclusiveRange(0, level.size - 1));
          expect(dot.col, inInclusiveRange(0, level.size - 1));
        }
      }
    });

    test('places checkpoints in order along a complete adjacent route', () {
      for (var levelNumber = 1; levelNumber <= 30; levelNumber++) {
        final level = LevelGenerator.generate(levelNumber);
        final route = LevelGenerator.referenceRoute(levelNumber);

        expect(route, hasLength(level.size * level.size));
        var previousIndex = -1;
        for (final dot in level.dots) {
          final index = route.indexWhere(
            (point) => point.row == dot.row && point.col == dot.col,
          );
          expect(index, greaterThan(previousIndex));
          previousIndex = index;
        }
        for (var index = 1; index < route.length; index++) {
          final rowDistance = (route[index].row - route[index - 1].row).abs();
          final colDistance = (route[index].col - route[index - 1].col).abs();
          expect(rowDistance + colDistance, 1);
        }
      }
    });

    test('rejects level numbers below one', () {
      expect(() => LevelGenerator.generate(0), throwsArgumentError);
    });

    test('only accepts an ordered, non-overlapping adjacent path ending on the last checkpoint', () {
      final level = Level(
        number: 1,
        size: 2,
        dots: const [
          CellData(row: 0, col: 0, number: 1),
          CellData(row: 0, col: 1, number: 2),
          CellData(row: 1, col: 1, number: 3),
          CellData(row: 1, col: 0, number: 4),
        ],
      );
      const correctPath = [Point(0, 0), Point(0, 1), Point(1, 1), Point(1, 0)];

      expect(ZipPathValidator.isSolved(level, correctPath), isTrue);
      expect(
        ZipPathValidator.isSolved(level, const [
          Point(0, 0),
          Point(0, 1),
          Point(0, 0),
          Point(1, 0),
        ]),
        isFalse,
      );
      expect(
        ZipPathValidator.isSolved(level, const [
          Point(0, 0),
          Point(1, 1),
          Point(0, 1),
          Point(1, 0),
        ]),
        isFalse,
      );
      expect(
        ZipPathValidator.isSolved(
          Level(
            number: 1,
            size: 2,
            dots: const [
              CellData(row: 0, col: 0, number: 1),
              CellData(row: 0, col: 1, number: 3),
              CellData(row: 1, col: 1, number: 2),
              CellData(row: 1, col: 0, number: 4),
            ],
          ),
          correctPath,
        ),
        isFalse,
      );
      expect(
        ZipPathValidator.isSolved(level, const [
          Point(0, 1),
          Point(0, 0),
          Point(1, 0),
          Point(1, 1),
        ]),
        isFalse,
      );
    });

    test('requires the full grid and ending on the last checkpoint', () {
      final level = Level(
        number: 1,
        size: 3,
        dots: const [
          CellData(row: 0, col: 0, number: 1),
          CellData(row: 0, col: 1, number: 2),
          CellData(row: 0, col: 2, number: 3),
        ],
      );

      expect(
        ZipPathValidator.isSolved(level, const [
          Point(0, 0),
          Point(0, 1),
          Point(0, 2),
        ]),
        isFalse,
      );
      expect(
        ZipPathValidator.isSolved(level, const [Point(0, 0), Point(0, 1)]),
        isFalse,
      );
      expect(
        ZipPathValidator.isSolved(level, const [
          Point(0, 0),
          Point(1, 0),
          Point(2, 0),
          Point(2, 1),
          Point(2, 2),
          Point(1, 2),
          Point(1, 1),
          Point(0, 1),
          Point(0, 2),
        ]),
        isTrue,
      );
    });

    test('stays solvable along the reference route despite walls', () {
      for (var levelNumber = 1; levelNumber <= 60; levelNumber++) {
        final level = LevelGenerator.generate(levelNumber);
        final route = LevelGenerator.referenceRoute(levelNumber);
        expect(
          ZipPathValidator.isSolved(level, route),
          isTrue,
          reason: 'level $levelNumber should be solvable',
        );
      }
    });
  });

  group('ZipPathValidator', () {
    test('rejects paths crossing walls', () {
      const dots = [
        CellData(row: 0, col: 0, number: 1),
        CellData(row: 0, col: 1, number: 2),
        CellData(row: 1, col: 1, number: 3),
        CellData(row: 1, col: 0, number: 4),
      ];
      const path = [Point(0, 0), Point(0, 1), Point(1, 1), Point(1, 0)];
      final open = Level(number: 1, size: 2, dots: dots);
      final walled = Level(
        number: 1,
        size: 2,
        dots: dots,
        walls: const [Level.wallRight, 0, 0, 0],
      );

      expect(ZipPathValidator.isSolved(open, path), isTrue);
      expect(ZipPathValidator.isSolved(walled, path), isFalse);
    });

    test('requires every cell of the grid', () {
      final level = Level(
        number: 25,
        size: 3,
        dots: const [
          CellData(row: 0, col: 0, number: 1),
          CellData(row: 0, col: 1, number: 2),
          CellData(row: 0, col: 2, number: 3),
        ],
      );

      expect(
        ZipPathValidator.isSolved(level, const [
          Point(0, 0),
          Point(0, 1),
          Point(0, 2),
        ]),
        isFalse,
      );
      expect(
        ZipPathValidator.isSolved(level, const [
          Point(0, 0),
          Point(1, 0),
          Point(2, 0),
          Point(2, 1),
          Point(2, 2),
          Point(1, 2),
          Point(1, 1),
          Point(0, 1),
          Point(0, 2),
        ]),
        isTrue,
      );
    });
  });

  testWidgets('shows the level, advances, and opens saved times', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ZipGameApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jouer'));
    await tester.pumpAndSettle();

    expect(find.text('Niveau 1'), findsOneWidget);
    await tester.ensureVisible(find.text('Suivant'));
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    expect(find.text('Niveau 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Temps réalisés'));
    await tester.pumpAndSettle();
    expect(find.text('Temps réalisés'), findsOneWidget);
    expect(
      find.text('Terminez un niveau pour enregistrer votre temps.'),
      findsOneWidget,
    );
  });

  testWidgets('lists every saved attempt and the best time', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: LevelTimesPage(
          completedTimes: {
            2: [65, 42],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Niveau 2'), findsOneWidget);
    expect(find.text('2 réussites'), findsOneWidget);
    expect(find.text('00:42'), findsOneWidget);

    await tester.tap(find.text('Niveau 2'));
    await tester.pumpAndSettle();
    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('00:42'), findsWidgets);
  });

  testWidgets(
    'shows success once the last checkpoint is reached, then advances in 5s',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const ZipGameApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jouer'));
      await tester.pumpAndSettle();

      final level = LevelGenerator.generate(1);
      final route = LevelGenerator.referenceRoute(1);

      final board = find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is ZipBoardPainter,
      );
      await tester.ensureVisible(board);
      await tester.pumpAndSettle();
      final origin = tester.getTopLeft(board);
      final cellSize = tester.getSize(board).width / level.size;
      Offset cellCenter(Point point) => Offset(
        origin.dx + (point.col + 0.5) * cellSize,
        origin.dy + (point.row + 0.5) * cellSize,
      );

      final finishIndex = route.length - 1;

      final gesture = await tester.startGesture(cellCenter(route.first));
      for (final point in route.skip(1)) {
        await gesture.moveTo(cellCenter(point));
        await tester.pump();
      }
      await gesture.up();
      await tester.pump();

      final tracedPath =
          (tester.widget<CustomPaint>(board).painter as ZipBoardPainter).path;
      expect(tracedPath, hasLength(finishIndex + 1));

      var waits = 0;
      while (find.text('Niveau réussi !').evaluate().isEmpty && waits < 80) {
        await tester.pump(const Duration(milliseconds: 250));
        waits++;
      }
      expect(find.text('Niveau réussi !'), findsOneWidget);
      expect(find.text('Go !'), findsOneWidget);
      expect(find.text('Rejouer'), findsOneWidget);
      expect(find.text('Niveau 1'), findsOneWidget);

      waits = 0;
      while (find.text('Niveau 2').evaluate().isEmpty && waits < 40) {
        await tester.pump(const Duration(milliseconds: 250));
        waits++;
      }
      await tester.pumpAndSettle();
      expect(find.text('Niveau 2'), findsOneWidget);
    },
  );
}
