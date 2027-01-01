import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';
import '../domain/ai.dart';
import '../domain/board.dart';
import '../domain/solver.dart';
import 'board_painter.dart';

/// Phases of a Color Link match.
enum _Phase { playing, aiThinking, aiProving, humanProof, roundOver }

const int _proofTimeLimit = 90;

/// Color Link game screen: human vs AI, best-of-3 rounds, IMPOSSIBLE
/// declarations with a manual proof mode for the human player.
class ColorLinkScreen extends StatefulWidget {
  const ColorLinkScreen({super.key});

  @override
  State<ColorLinkScreen> createState() => _ColorLinkScreenState();
}

class _ColorLinkScreenState extends State<ColorLinkScreen> {
  // ---- Configuration -----------------------------------------------------
  int _gridSize = 10;
  AiDifficulty _difficulty = AiDifficulty.medium;

  // ---- Match / round state ----------------------------------------------
  ColorLinkBoard _board = ColorLinkBoard.empty(10);
  _Phase _phase = _Phase.playing;
  int _round = 1;
  final Map<String, int> _scores = {'human': 0, 'ai': 0};
  bool _humanTurn = true;
  int _piecesToPlace = 1;
  int _placedThisTurn = 0;
  int _firstLetterThisTurn = -1;
  int? _selectedLetter;
  String? _message;
  final math.Random _rng = math.Random();

  // ---- Proof mode (human draws the paths) ---------------------------------
  final Map<int, List<int>> _proofPaths = {};
  int? _proofLetter;
  int? _proofGoal;
  List<int> _livePath = [];
  int _proofSecondsLeft = _proofTimeLimit;
  Timer? _proofTimer;

  // ---- AI proof animation -------------------------------------------------
  Map<int, List<int>> _aiProofPaths = {};
  final Map<int, List<int>> _aiShownPaths = {};
  Timer? _aiProofTimer;
  final List<int> _aiProofOrder = [];
  int _aiProofIndex = 0;

  @override
  void initState() {
    super.initState();
    _startRound();
  }

  @override
  void dispose() {
    _proofTimer?.cancel();
    _aiProofTimer?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Round / turn orchestration
  // ------------------------------------------------------------------

  void _startMatch() {
    setState(() {
      _scores['human'] = 0;
      _scores['ai'] = 0;
      _round = 1;
      _proofPaths.clear();
      _aiProofPaths = {};
      _aiShownPaths.clear();
    });
    _startRound();
  }

  void _startRound() {
    _proofTimer?.cancel();
    _aiProofTimer?.cancel();
    setState(() {
      _board = ColorLinkBoard.empty(_gridSize);
      _phase = _Phase.playing;
      // Odd rounds: human starts. Even rounds: AI starts.
      _humanTurn = _round.isOdd;
      _piecesToPlace = 1;
      _placedThisTurn = 0;
      _firstLetterThisTurn = -1;
      _selectedLetter = null;
      _message = _humanTurn
          ? 'À vous : placez 1 pièce pour ouvrir la manche.'
          : 'L’IA ouvre la manche…';
      _proofPaths.clear();
      _livePath = [];
      _proofLetter = null;
      _aiProofPaths = {};
      _aiShownPaths.clear();
    });
    if (!_humanTurn) _aiTurn();
  }

  void _passTurn() {
    setState(() {
      _phase = _Phase.playing;
      _humanTurn = !_humanTurn;
      _piecesToPlace = 2;
      _placedThisTurn = 0;
      _firstLetterThisTurn = -1;
      _selectedLetter = null;
      _message = null;
    });
    if (_humanTurn) {
      setState(
        () => _message = 'À vous : placez 2 pièces de couleurs différentes.',
      );
    } else {
      _aiTurn();
    }
  }

  Future<void> _aiTurn() async {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.aiThinking;
      _message = 'Tour de l’IA…';
    });

    // The AI declares IMPOSSIBLE when the board is provably unsolvable.
    final status = await checkBoardAsync(_board);
    if (!mounted) return;
    if (status == SolveStatus.unsolvable) {
      _aiDeclaresImpossible();
      return;
    }

    final decision = chooseAiMove(
      _board,
      _piecesToPlace,
      difficulty: _difficulty,
      random: _rng,
    );
    if (!mounted) return;
    if (decision.declaresImpossible) {
      _aiDeclaresImpossible();
      return;
    }

    for (final placement in decision.placements) {
      if (!mounted) return;
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      setState(() {
        _board = _board.withPiece(
          placement.row,
          placement.col,
          placement.letter,
        );
      });
      if (_board.placedCount >= ColorLinkBoard.totalPieces) {
        await _resolveFullBoard(moverIsHuman: false);
        return;
      }
    }
    if (!mounted) return;
    _passTurn();
  }

  void _aiDeclaresImpossible() {
    setState(() {
      _phase = _Phase.humanProof;
      _message = 'L’IA déclare la grille IMPOSSIBLE ! Prouvez le contraire en traçant tous les chemins (90 s).';
      _proofSecondsLeft = _proofTimeLimit;
    });
    _startProofTimer();
  }

  void _startProofTimer() {
    _proofTimer?.cancel();
    _proofTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _proofSecondsLeft--);
      if (_proofSecondsLeft <= 0) {
        timer.cancel();
        _endRound('ai', detail: 'Temps de preuve écoulé.');
      }
    });
  }

  // ------------------------------------------------------------------
  // Human placement
  // ------------------------------------------------------------------

  void _onCellTap(int row, int col) {
    if (_phase != _Phase.playing ||
        !_humanTurn ||
        _placedThisTurn >= _piecesToPlace) {
      return;
    }
    final letter = _selectedLetter;
    if (letter == null) {
      setState(
        () => _message = 'Choisissez d’abord une lettre dans le tiroir.',
      );
      return;
    }
    if (!_board.isEmpty(row, col)) {
      setState(() => _message = 'Cette case est déjà occupée.');
      return;
    }
    if (!_board.canPlaceLetter(letter)) {
      setState(
        () => _message =
            'La lettre ${ColorLinkBoard.letterLabel(letter)} est déjà complète (2 pièces).',
      );
      return;
    }
    if (_placedThisTurn == 1 && letter == _firstLetterThisTurn) {
      setState(
        () => _message =
            'Les 2 pièces d’un tour doivent être de couleurs différentes.',
      );
      return;
    }

    setState(() {
      _board = _board.withPiece(row, col, letter);
      if (_placedThisTurn == 0) _firstLetterThisTurn = letter;
      _placedThisTurn++;
      _message = null;
    });

    if (_board.placedCount >= ColorLinkBoard.totalPieces) {
      _resolveFullBoard(moverIsHuman: true);
      return;
    }
    if (_placedThisTurn >= _piecesToPlace) {
      _passTurn();
    } else {
      setState(() => _message = 'Placez la 2ᵉ pièce (lettre différente).');
    }
  }

  /// Board completely filled: last mover wins if unsolvable, draw otherwise.
  Future<void> _resolveFullBoard({required bool moverIsHuman}) async {
    setState(() => _phase = _Phase.aiThinking);
    final status = await checkBoardAsync(_board);
    if (!mounted) return;
    if (status == SolveStatus.solvable) {
      _endRound('draw', detail: 'Les 28 pièces sont posées : manche nulle.');
    } else {
      // 'unsolvable' or 'unknown': benefit of the doubt goes against the
      // last mover — the opponent would have declared IMPOSSIBLE.
      _endRound(moverIsHuman ? 'ai' : 'human');
    }
  }

  // ------------------------------------------------------------------
  // IMPOSSIBLE declarations
  // ------------------------------------------------------------------

  void _humanDeclaresImpossible() {
    setState(() {
      _phase = _Phase.aiProving;
      _message = 'L’IA tente de prouver que la grille est valide…';
    });
    _proveWithSolver();
  }

  Future<void> _proveWithSolver() async {
    final result = await solveBoardAsync(_board);
    if (!mounted) return;
    if (result.status == SolveStatus.solvable) {
      _aiProofPaths = result.paths;
      _aiProofOrder
        ..clear()
        ..addAll(result.paths.keys.toList()..sort());
      _aiProofIndex = 0;
      _aiShownPaths.clear();
      _animateAiProof();
    } else {
      // Solver could not prove validity: the human's claim stands.
      _endRound('human', detail: 'L’IA n’a pas pu prouver la grille.');
    }
  }

  void _animateAiProof() {
    _aiProofTimer?.cancel();
    _aiProofTimer = Timer.periodic(const Duration(milliseconds: 650), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_aiProofIndex >= _aiProofOrder.length) {
        timer.cancel();
        _endRound(
          'ai',
          detail: 'Preuve de l’IA réussie : la grille était valide.',
        );
        return;
      }
      final letter = _aiProofOrder[_aiProofIndex++];
      setState(() {
        _aiShownPaths[letter] = _aiProofPaths[letter]!;
      });
    });
  }

  // ------------------------------------------------------------------
  // Human proof mode — manual path drawing
  // ------------------------------------------------------------------

  Set<int> get _pendingProofLetters {
    final result = <int>{};
    for (var letter = 0; letter < ColorLinkBoard.letterCount; letter++) {
      if (_board.countOf(letter) > 0) result.add(letter);
    }
    return result;
  }

  int? _connectorGoalFor(int letter, int startIndex) {
    final pieces = _board.piecesOf(letter);
    if (pieces.length != 2) return null; // orphan: any empty cell
    final a = _board.cellIndex(pieces[0].row, pieces[0].col);
    final b = _board.cellIndex(pieces[1].row, pieces[1].col);
    if (startIndex == a) return b;
    if (startIndex == b) return a;
    return null;
  }

  bool _proofCellBlocked(int cell) {
    // Cells used by already-validated proof paths.
    for (final path in _proofPaths.values) {
      if (path.contains(cell)) return true;
    }
    return false;
  }

  void _onProofPanDown(DragDownDetails details, BoxConstraints constraints) {
    final cellSize = constraints.maxWidth / _board.size;
    final col = (details.localPosition.dx / cellSize).floor();
    final row = (details.localPosition.dy / cellSize).floor();
    if (!_board.inBounds(row, col)) return;
    final index = _board.cellIndex(row, col);
    final letter = _board.atIndex(index);
    if (letter < 0) return;
    // Must start on a piece whose connector still needs (re)drawing — every
    // connector may be redrawn, which clears its previous proof path.
    setState(() {
      _proofLetter = letter;
      _proofGoal = _connectorGoalFor(letter, index);
      _proofPaths.remove(letter);
      _livePath = [index];
      _message = null;
    });
  }

  void _onProofPanUpdate(
    DragUpdateDetails details,
    BoxConstraints constraints,
  ) {
    if (_proofLetter == null || _livePath.isEmpty) return;
    final cellSize = constraints.maxWidth / _board.size;
    final col = (details.localPosition.dx / cellSize).floor();
    final row = (details.localPosition.dy / cellSize).floor();
    if (!_board.inBounds(row, col)) return;
    final index = _board.cellIndex(row, col);
    if (index == _livePath.last) return;

    // Backtrack one cell (same gesture as the ZIP game).
    if (_livePath.length >= 2 && _livePath[_livePath.length - 2] == index) {
      setState(() => _livePath.removeLast());
      return;
    }
    if (_livePath.contains(index)) return;

    final last = _livePath.last;
    final adjacent =
        (_board.rowOf(last) - row).abs() + (_board.colOf(last) - col).abs() ==
        1;
    if (!adjacent) return;

    final isGoal = _proofGoal != null && index == _proofGoal;
    final goalReached = _proofGoal != null && _livePath.contains(_proofGoal!);
    final cellLetter = _board.atIndex(index);

    bool allowed;
    if (cellLetter >= 0) {
      // Only the connector's own goal piece may be entered, as final cell.
      allowed = isGoal && !goalReached;
    } else {
      allowed = !goalReached && !_proofCellBlocked(index);
    }
    if (!allowed) return;

    setState(() => _livePath.add(index));
  }

  void _finishProofPath() {
    if (_proofLetter == null || _livePath.isEmpty) return;
    final letter = _proofLetter!;
    final path = List<int>.of(_livePath);
    final pieces = _board.piecesOf(letter);

    String? error;
    if (path.length < kMinPathLength) {
      error =
          'Chemin trop court : ${path.length} cases (minimum $kMinPathLength).';
    } else if (pieces.length == 2) {
      final a = _board.cellIndex(pieces[0].row, pieces[0].col);
      final b = _board.cellIndex(pieces[1].row, pieces[1].col);
      final ends = {path.first, path.last};
      if (!(ends.contains(a) && ends.contains(b))) {
        error =
            'Le chemin doit relier les deux pièces ${ColorLinkBoard.letterLabel(letter)}.';
      }
    } else {
      // Orphan: the last cell must be empty (partner placement spot).
      if (_board.atIndex(path.last) != -1) {
        error = 'La pièce seule doit aboutir sur une case vide.';
      }
    }

    setState(() {
      if (error == null) {
        _proofPaths[letter] = path;
        _message =
            'Chemin ${ColorLinkBoard.letterLabel(letter)} validé (${path.length} cases).';
      } else {
        _message = error;
      }
      _proofLetter = null;
      _proofGoal = null;
      _livePath = [];
    });
  }

  void _clearProofProgress() {
    setState(() {
      _proofPaths.clear();
      _livePath = [];
      _proofLetter = null;
      _proofGoal = null;
      _message = null;
    });
  }

  void _validateHumanProof() {
    final pending = _pendingProofLetters;
    final missing = pending.where((l) => !_proofPaths.containsKey(l));
    if (missing.isNotEmpty) {
      setState(
        () => _message =
            'Il manque les chemins pour : ${missing.map(ColorLinkBoard.letterLabel).join(', ')}.',
      );
      return;
    }
    _proofTimer?.cancel();
    _endRound('human', detail: 'Preuve réussie : la grille était valide.');
  }

  // ------------------------------------------------------------------
  // Round / match end
  // ------------------------------------------------------------------

  void _endRound(String winner, {String? detail}) {
    _proofTimer?.cancel();
    _aiProofTimer?.cancel();
    if (winner == 'human') _scores['human'] = _scores['human']! + 1;
    if (winner == 'ai') _scores['ai'] = _scores['ai']! + 1;
    final matchOver = _scores['human'] == 2 || _scores['ai'] == 2;
    setState(() => _phase = _Phase.roundOver);

    final title = switch (winner) {
      'human' => 'Manche gagnée !',
      'ai' => 'Manche perdue',
      _ => 'Manche nulle',
    };
    final subtitle = matchOver
        ? (_scores['human'] == 2 ? 'Victoire !' : 'Défaite…')
        : 'Score : Vous ${_scores['human']} — ${_scores['ai']} IA';

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(
          '${detail != null ? '$detail\n\n' : ''}$subtitle\n'
          'Manches : ${_scores['human']} — ${_scores['ai']}',
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (matchOver) {
                _startMatch();
              } else {
                setState(() => _round++);
                _startRound();
              }
            },
            child: Text(matchOver ? 'Rejouer' : 'Manche suivante'),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Options & rules dialogs
  // ------------------------------------------------------------------

  Future<void> _showOptions() async {
    var size = _gridSize;
    var difficulty = _difficulty;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Options'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Taille de la grille'),
              Wrap(
                spacing: 8,
                children: [10, 12].map((s) {
                  return ChoiceChip(
                    label: Text('$s×$s'),
                    selected: size == s,
                    onSelected: (_) => setDialogState(() => size = s),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text('Difficulté de l’IA'),
              Wrap(
                spacing: 8,
                children: AiDifficulty.values.map((d) {
                  return ChoiceChip(
                    label: Text(switch (d) {
                      AiDifficulty.easy => 'Facile',
                      AiDifficulty.medium => 'Moyen',
                      AiDifficulty.hard => 'Difficile',
                    }),
                    selected: difficulty == d,
                    onSelected: (_) => setDialogState(() => difficulty = d),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Nouvelle partie'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      setState(() {
        _gridSize = size;
        _difficulty = difficulty;
      });
      _startMatch();
    }
  }

  void _showRules() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Règles — Color Link'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('• 14 paires de couleurs (A à N), 2 pièces chacune.'),
              SizedBox(height: 8),
              Text(
                '• Premier tour : 1 pièce. Tours suivants : 2 pièces de couleurs différentes.',
              ),
              SizedBox(height: 8),
              Text(
                '• Toutes les pièces posées doivent être reliables par des chemins orthogonaux de 6 cases minimum, sans se croiser ni traverser une pièce.',
              ),
              SizedBox(height: 8),
              Text(
                '• Une pièce seule (orpheline) doit pouvoir atteindre une case vide par un chemin de 6 cases minimum.',
              ),
              SizedBox(height: 8),
              Text(
                '• « IMPOSSIBLE » : à votre tour, si vous pensez la grille insoluble, déclarez-le. L’adversaire doit alors tracer tous les chemins valides pour faire ses preuves.',
              ),
              SizedBox(height: 8),
              Text('• Match en best-of-3 manches.'),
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

  // ------------------------------------------------------------------
  // UI
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final pending = _pendingProofLetters;
    final allPaths = <int, List<int>>{..._proofPaths, ..._aiShownPaths};

    return Scaffold(
      backgroundColor: zipBackground,
      appBar: AppBar(
        backgroundColor: zipBackground,
        foregroundColor: Colors.white,
        title: const Text(
          'Color Link',
          style: TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'Règles',
            onPressed: _showRules,
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Options',
            onPressed: _showOptions,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildScoreBar(),
            // Fixed-height message area: the board must not jump when a
            // message appears or disappears.
            SizedBox(
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: _message == null
                    ? null
                    : Text(
                        _message!,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _phase == _Phase.humanProof
                              ? Colors.orangeAccent
                              : Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
            Expanded(
              child: Center(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final boardSize = math.min(
                      constraints.maxWidth - 24,
                      constraints.maxHeight - 24,
                    );
                    return SizedBox(
                      width: boardSize,
                      height: boardSize,
                      child: GestureDetector(
                        onTapUp: _phase == _Phase.playing && _humanTurn
                            ? (details) {
                                final cellSize = boardSize / _board.size;
                                final col =
                                    (details.localPosition.dx / cellSize)
                                        .floor();
                                final row =
                                    (details.localPosition.dy / cellSize)
                                        .floor();
                                _onCellTap(row, col);
                              }
                            : null,
                        onPanDown: _phase == _Phase.humanProof
                            ? (d) => _onProofPanDown(d, constraints)
                            : null,
                        onPanUpdate: _phase == _Phase.humanProof
                            ? (d) => _onProofPanUpdate(d, constraints)
                            : null,
                        onPanEnd: _phase == _Phase.humanProof
                            ? (_) => _finishProofPath()
                            : null,
                        onPanCancel: _phase == _Phase.humanProof
                            ? _finishProofPath
                            : null,
                        child: CustomPaint(
                          painter: ColorLinkBoardPainter(
                            sizeGrid: _board.size,
                            cells: _board.cells,
                            paths: allPaths,
                            livePath: _livePath,
                            liveLetter: _proofLetter,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            _buildBottomPanel(pending),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _scoreChip('Vous', _scores['human']!, Colors.white),
          const SizedBox(width: 12),
          _scoreChip('IA', _scores['ai']!, Colors.white70),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Manche $_round',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              Text(
                _phase == _Phase.aiThinking || _phase == _Phase.aiProving
                    ? 'Tour de l’IA'
                    : _phase == _Phase.humanProof
                    ? 'Preuve — $_proofSecondsLeft s'
                    : _humanTurn
                    ? 'Votre tour'
                    : 'Tour de l’IA',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _scoreChip(String label, int score, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$label  $score',
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildBottomPanel(Set<int> pendingProof) {
    if (_phase == _Phase.humanProof) return _buildProofPanel(pendingProof);
    if (_phase == _Phase.aiProving || _phase == _Phase.aiThinking) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_phase == _Phase.roundOver) {
      return const SizedBox(height: 20);
    }
    return _buildTray();
  }

  Widget _buildTray() {
    final remaining = _board.remainingByLetter();
    final interactive =
        _phase == _Phase.playing &&
        _humanTurn &&
        _placedThisTurn < _piecesToPlace;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (interactive && _piecesToPlace == 2 && _placedThisTurn == 1)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              '2ᵉ pièce — lettre différente requise',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var letter = 0; letter < ColorLinkBoard.letterCount; letter++)
              _letterChip(letter, remaining[letter]!, interactive),
          ],
        ),
        const SizedBox(height: 8),
        if (interactive && _placedThisTurn == 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
              ),
              onPressed: _humanDeclaresImpossible,
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('IMPOSSIBLE'),
            ),
          )
        else
          const SizedBox(height: 18),
      ],
    );
  }

  Widget _letterChip(int letter, int remainingCount, bool interactive) {
    final enabled =
        interactive &&
        remainingCount > 0 &&
        !(_placedThisTurn == 1 && letter == _firstLetterThisTurn);
    final selected = _selectedLetter == letter;
    final color = kLinkColors[letter];
    return GestureDetector(
      onTap: enabled
          ? () => setState(() {
              _selectedLetter = letter;
              _message = null;
            })
          : null,
      child: Opacity(
        opacity: remainingCount == 0 ? 0.25 : 1,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? Colors.white : Colors.transparent,
              width: selected ? 3 : 0,
            ),
            boxShadow: selected
                ? [BoxShadow(color: color, blurRadius: 8)]
                : null,
          ),
          child: Stack(
            children: [
              Center(
                child: Text(
                  ColorLinkBoard.letterLabel(letter),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              if (remainingCount < 2)
                Positioned(
                  right: 3,
                  bottom: 1,
                  child: Text(
                    '$remainingCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProofPanel(Set<int> pendingProof) {
    final proven = _proofPaths.keys.toSet();
    final liveLength = _livePath.length;
    final liveValid = liveLength >= kMinPathLength;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Chemins à tracer : ',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
            ),
            for (final letter in pendingProof.toList()..sort())
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: proven.contains(letter)
                        ? kLinkColors[letter]
                        : Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text(
                      proven.contains(letter)
                          ? '✓'
                          : ColorLinkBoard.letterLabel(letter),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _livePath.isEmpty
              ? 'Glissez d’une pièce vers sa paire (ou une case vide) — 6 cases minimum'
              : 'Longueur : $liveLength cases ${liveValid ? '✓' : '(min. 6)'}',
          style: TextStyle(
            color: liveValid ? Colors.greenAccent : Colors.orangeAccent,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _proofPaths.isNotEmpty ? _clearProofProgress : null,
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Tout effacer'),
            ),
            FilledButton.icon(
              onPressed: proven.length == pendingProof.length
                  ? _validateHumanProof
                  : null,
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Valider ma solution'),
            ),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
