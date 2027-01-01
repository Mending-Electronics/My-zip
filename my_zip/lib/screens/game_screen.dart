import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_theme.dart';
import '../game/level_generator.dart';
import '../game/path_validator.dart';
import '../models/game_models.dart';
import '../utils/format.dart';
import '../widgets/board_painter.dart';
import '../widgets/celebration_overlay.dart';
import '../widgets/level_success_dialog.dart';
import '../widgets/statistic.dart';
import 'home_page.dart';
import 'level_times_page.dart';

/// Main game screen: renders the ZIP board, handles pan gestures to draw the
/// path, runs the chrono, and orchestrates win celebration + level flow.
class ZipGameScreen extends StatefulWidget {
  final int? initialLevelNumber;

  const ZipGameScreen({super.key, this.initialLevelNumber});

  @override
  State<ZipGameScreen> createState() => _ZipGameScreenState();
}

class _ZipGameScreenState extends State<ZipGameScreen> {
  late int _currentLevelNumber = widget.initialLevelNumber ?? 1;
  late Level _currentLevel = LevelGenerator.generate(_currentLevelNumber);
  List<Point> _path = [];
  final Map<int, List<int>> _completedTimes = {};
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isLoadingTimes = true;
  bool _levelCompleted = false;
  bool _celebrating = false;
  bool _isNewRecord = false;
  bool _isDialogShowing = false;
  bool _isDrawing = false;
  bool _showSolution = false;
  String? _storageError;
  String? _feedbackMessage;

  @override
  void initState() {
    super.initState();
    _persistLevel(_currentLevelNumber);
    _resetPath();
    _loadTimes();
    _startTimer();
  }

  Future<void> _persistLevel(int levelNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('last_level', levelNumber);
    } on Exception {
      // Best-effort persistence only.
    }
  }

  Future<void> _loadTimes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final times = <int, List<int>>{};
      for (final key in prefs.getKeys()) {
        if (!key.startsWith('level_times_')) continue;
        final levelNumber = int.tryParse(key.substring('level_times_'.length));
        if (levelNumber == null || levelNumber < 1) continue;
        final values = prefs.getStringList(key) ?? const <String>[];
        times[levelNumber] = values.map(int.parse).toList();
      }
      if (!mounted) return;
      setState(() {
        _completedTimes
          ..clear()
          ..addAll(times);
        _isLoadingTimes = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _storageError = 'Impossible de charger les temps : $error';
        _isLoadingTimes = false;
      });
    }
  }

  Future<void> _saveTime(int levelNumber, int seconds) async {
    final times = [...?_completedTimes[levelNumber], seconds];
    setState(() {
      _completedTimes[levelNumber] = times;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList(
        'level_times_$levelNumber',
        times.map((time) => time.toString()).toList(),
      );
      if (!saved && mounted) {
        setState(() {
          _storageError =
              'Impossible d’enregistrer le temps du niveau $levelNumber.';
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _storageError = 'Impossible d’enregistrer le temps : $error';
        });
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _stopwatch
      ..reset()
      ..start();
    _elapsedSeconds = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _levelCompleted) return;
      setState(() {
        _elapsedSeconds = _stopwatch.elapsed.inSeconds;
      });
    });
  }

  void _resetPath() {
    final start = _currentLevel.dots.firstWhere((dot) => dot.number == 1);
    _path = [Point(start.row, start.col)];
  }

  void _loadLevel(int levelNumber) {
    if (_isDialogShowing) {
      Navigator.of(context, rootNavigator: true).pop();
      _isDialogShowing = false;
    }
    setState(() {
      _currentLevelNumber = levelNumber;
      _persistLevel(levelNumber);
      _currentLevel = LevelGenerator.generate(levelNumber);
      _levelCompleted = false;
      _celebrating = false;
      _isDrawing = false;
      _showSolution = false;
      _feedbackMessage = null;
      _resetPath();
    });
    _startTimer();
  }

  void _resetCurrentLevel() {
    if (_levelCompleted) return;
    setState(() {
      _resetPath();
      _feedbackMessage = null;
    });
  }

  bool _isValidMove(int row, int col) {
    if (_path.isEmpty) return false;
    final last = _path.last;
    final isAdjacent = (last.row - row).abs() + (last.col - col).abs() == 1;
    if (!isAdjacent) return false;
    if (_currentLevel.hasWallBetween(last, Point(row, col))) return false;
    return !_path.any((point) => point.row == row && point.col == col);
  }

  void _handlePanDown(DragDownDetails details, BoxConstraints constraints) {
    if (_levelCompleted) return;
    final cellSize = constraints.maxWidth / _currentLevel.size;
    final col = (details.localPosition.dx / cellSize).floor();
    final row = (details.localPosition.dy / cellSize).floor();
    final last = _path.last;
    if (row != last.row || col != last.col) {
      setState(() {
        _isDrawing = false;
        _feedbackMessage = _path.length == 1
            ? 'Commencez le tracé sur le point 1.'
            : 'Reprenez le tracé sur sa dernière case.';
      });
      return;
    }
    setState(() {
      _isDrawing = true;
      _feedbackMessage = null;
    });
  }

  void _handlePanUpdate(DragUpdateDetails details, BoxConstraints constraints) {
    if (!_isDrawing || _path.isEmpty || _levelCompleted) return;

    final cellSize = constraints.maxWidth / _currentLevel.size;
    final lastPoint = _path.last;
    final previousPosition = Offset(
      (lastPoint.col + 0.5) * cellSize,
      (lastPoint.row + 0.5) * cellSize,
    );
    final distance = (details.localPosition - previousPosition).distance;
    final steps = math.max(1, (distance / (cellSize / 4)).ceil());
    for (
      var step = 1;
      step <= steps && _isDrawing && !_levelCompleted;
      step++
    ) {
      final position = Offset.lerp(
        previousPosition,
        details.localPosition,
        step / steps,
      )!;
      _handleTouch(position, constraints);
    }
  }

  void _handleTouch(Offset localPosition, BoxConstraints constraints) {
    if (_levelCompleted) return;
    final cellSize = constraints.maxWidth / _currentLevel.size;
    final col = (localPosition.dx / cellSize).floor();
    final row = (localPosition.dy / cellSize).floor();

    if (row < 0 ||
        row >= _currentLevel.size ||
        col < 0 ||
        col >= _currentLevel.size) {
      return;
    }

    if (_path.length > 1) {
      final secondLast = _path[_path.length - 2];
      if (secondLast.row == row && secondLast.col == col) {
        setState(() {
          _path = _path.sublist(0, _path.length - 1);
          _feedbackMessage = null;
        });
        return;
      }
    }

    if (!_isValidMove(row, col)) return;

    final targetDot = _currentLevel.dots.where(
      (dot) => dot.row == row && dot.col == col,
    );
    if (targetDot.isNotEmpty) {
      final dotNumber = targetDot.first.number;
      if (dotNumber != _countValidatedDots() + 1) {
        setState(() {
          _resetPath();
          _isDrawing = false;
          _feedbackMessage = 'Mauvais ordre : le parcours a été réinitialisé. Le chrono continue.';
        });
        return;
      }
      if (dotNumber == _currentLevel.dots.length &&
          _path.length != _currentLevel.size * _currentLevel.size - 1) {
        setState(() {
          _feedbackMessage =
              'Le dernier point doit être la toute dernière case.';
        });
        return;
      }
    }

    setState(() {
      _path = [..._path, Point(row, col)];
      _feedbackMessage = null;
    });
    _checkWinCondition();
  }

  int _countValidatedDots() {
    var count = 0;
    for (var number = 1; number <= _currentLevel.dots.length; number++) {
      final dot = _currentLevel.dots.firstWhere(
        (candidate) => candidate.number == number,
      );
      if (_path.any((point) => point.row == dot.row && point.col == dot.col)) {
        count++;
      } else {
        break;
      }
    }
    return count;
  }

  void _checkWinCondition() {
    if (!ZipPathValidator.isSolved(_currentLevel, _path)) return;

    _stopwatch.stop();
    _timer?.cancel();
    final elapsed = _stopwatch.elapsed.inSeconds;
    final attempts = _completedTimes[_currentLevelNumber] ?? const <int>[];
    final isNewRecord =
        attempts.isNotEmpty && elapsed < attempts.reduce(math.min);
    setState(() {
      _levelCompleted = true;
      _elapsedSeconds = elapsed;
      _celebrating = true;
      _isNewRecord = isNewRecord;
    });
    _saveTime(_currentLevelNumber, elapsed);
  }

  void _onCelebrationFinished() {
    if (!mounted || !_celebrating) return;
    setState(() => _celebrating = false);
    _showSuccessModal();
  }

  void _showSuccessModal() {
    _isDialogShowing = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => LevelSuccessDialog(
        timeLabel: formatTime(_elapsedSeconds),
        onGo: _goToNextLevel,
        onReplay: () => _loadLevel(_currentLevelNumber),
      ),
    ).then((_) => _isDialogShowing = false);
  }

  void _goToNextLevel() {
    if (!_isDialogShowing) return;
    _loadLevel(_currentLevelNumber + 1);
  }

  void _showRules() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Règles — ZIP'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                '• Tracez un chemin en glissant à partir du point 1.',
              ),
              SizedBox(height: 8),
              Text(
                '• Reliez les chiffres dans l’ordre (1 → 2 → 3 …) en cases adjacentes.',
              ),
              SizedBox(height: 8),
              Text(
                '• Remplissez TOUTE la grille : le chemin doit passer par chaque case exactement une fois.',
              ),
              SizedBox(height: 8),
              Text(
                '• Le dernier chiffre doit se trouver sur la toute dernière case du parcours.',
              ),
              SizedBox(height: 8),
              Text(
                '• Les murs bloquent le tracé ; repassez sur la case précédente pour revenir en arrière.',
              ),
              SizedBox(height: 8),
              Text(
                '• Un mauvais chiffre réinitialise le parcours — mais le chrono continue.',
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Compris'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final attempts = _completedTimes[_currentLevelNumber] ?? const <int>[];
    final bestTime = attempts.isEmpty ? null : attempts.reduce(math.min);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Retour à l’accueil',
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              // Arrived via pushReplacement from the home page: go back to it.
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => const ZipHomePage()),
              );
            }
          },
        ),
        title: Text(
          'Niveau $_currentLevelNumber',
          style: const TextStyle(
            fontFamily: 'Fredoka',
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'Règles',
            onPressed: _showRules,
          ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Temps réalisés',
            onPressed: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute<void>(
                      builder: (_) => LevelTimesPage(
                        completedTimes: Map<int, List<int>>.from(
                          _completedTimes.map(
                            (level, times) => MapEntry(level, List.of(times)),
                          ),
                        ),
                      ),
                    ),
                  )
                  // Reload scores when coming back (e.g. after a reset or a
                  // replayed level) so records stay in sync.
                  .then((_) {
                    if (mounted) unawaited(_loadTimes());
                  });
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Recommencer le parcours',
            onPressed: _resetCurrentLevel,
          ),
        ],
      ),
      body: _isLoadingTimes
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    // Height reserved for stats, hint, buttons and spacing so
                    // the square board always fits without any scrolling.
                    var reserved = 190.0;
                    if (_storageError != null) reserved += 80;
                    if (zipDebugMode) reserved += 44;
                    final boardSize = math.min(
                      math.max(0.0, constraints.maxWidth - 32),
                      math.max(0.0, constraints.maxHeight - reserved),
                    );
                    return Column(
                      children: [
                        if (_storageError != null)
                          MaterialBanner(
                            content: Text(_storageError!),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    setState(() => _storageError = null),
                                child: const Text('Fermer'),
                              ),
                            ],
                          ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 24,
                          runSpacing: 8,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 70), // Ajuste cette valeur selon la taille de ta police
                              child: Statistic(
                                icon: Icons.timer,
                                label: formatTime(_elapsedSeconds),
                                color: zipAccent,
                              ),
                            ),
                            Statistic(
                              icon: Icons.emoji_events,
                              label: bestTime == null
                                  ? '--:--'
                                  : formatTime(bestTime),
                              color: zipLight,
                            ),
                            Statistic(
                              icon: Icons.circle_outlined,
                              label: '${_currentLevel.dots.length} chiffres',
                              color: zipAccentLight,
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 4,
                          ),
                          child: Text(
                            _feedbackMessage ?? 'Reliez les chiffres dans l’ordre en remplissant toute la grille.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _feedbackMessage == null
                                  ? zipLight.withValues(alpha: 0.7)
                                  : zipWarning,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Center(
                          child: Container(
                            width: boardSize,
                            height: boardSize,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: zipPrimary,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: zipAccent.withValues(alpha: 0.6),
                                width: 2,
                              ),
                            ),
                            child: LayoutBuilder(
                              builder: (context, boardConstraints) =>
                                  GestureDetector(
                                    onPanDown: (details) => _handlePanDown(
                                      details,
                                      boardConstraints,
                                    ),
                                    onPanUpdate: (details) => _handlePanUpdate(
                                      details,
                                      boardConstraints,
                                    ),
                                    onPanEnd: (_) => _isDrawing = false,
                                    onPanCancel: () => _isDrawing = false,
                                    child: CustomPaint(
                                      size: Size(
                                        boardConstraints.maxWidth,
                                        boardConstraints.maxHeight,
                                      ),
                                      painter: ZipBoardPainter(
                                        sizeGrid: _currentLevel.size,
                                        dots: _currentLevel.dots,
                                        path: _path,
                                        walls: _currentLevel.walls,
                                        solutionPath: _showSolution
                                            ? LevelGenerator.referenceRoute(
                                                _currentLevelNumber,
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _currentLevelNumber > 1
                                  ? () => _loadLevel(_currentLevelNumber - 1)
                                  : null,
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('Précédent'),
                            ),
                            FilledButton.icon(
                              onPressed: () =>
                                  _loadLevel(_currentLevelNumber + 1),
                              icon: const Icon(Icons.arrow_forward),
                              label: const Text('Suivant'),
                            ),
                          ],
                        ),
                        if (zipDebugMode)
                          TextButton.icon(
                            onPressed: () =>
                                setState(() => _showSolution = !_showSolution),
                            icon: Icon(
                              _showSolution
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: zipMint,
                            ),
                            label: Text(
                              _showSolution
                                  ? 'Masquer la solution'
                                  : 'Voir la solution',
                              style: const TextStyle(color: zipMint),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (_celebrating)
                  Positioned.fill(
                    child: AbsorbPointer(
                      child: CelebrationOverlay(
                        isRecord: _isNewRecord,
                        elapsedSeconds: _elapsedSeconds,
                        onFinished: _onCelebrationFinished,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
