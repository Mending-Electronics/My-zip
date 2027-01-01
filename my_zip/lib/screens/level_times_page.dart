import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_theme.dart';
import '../utils/format.dart';
import 'game_screen.dart';

/// Lists every completed level with its best time; tapping a level shows all
/// recorded attempts, and the replay button jumps straight into that level.
/// Also shows the player's global progression ratio and allows wiping every
/// recorded score after a confirmation.
class LevelTimesPage extends StatefulWidget {
  final Map<int, List<int>> completedTimes;

  const LevelTimesPage({super.key, required this.completedTimes});

  @override
  State<LevelTimesPage> createState() => _LevelTimesPageState();
}

class _LevelTimesPageState extends State<LevelTimesPage> {
  late final Map<int, List<int>> _times = Map<int, List<int>>.from(
    widget.completedTimes.map(
      (level, times) => MapEntry(level, List<int>.of(times)),
    ),
  );
  int _maxLevel = 1;

  @override
  void initState() {
    super.initState();
    _loadMaxLevel();
  }

  Future<void> _loadMaxLevel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final lastLevel = prefs.getInt('last_level') ?? 1;
      final highestCompleted = _times.keys.fold(1, math.max);
      setState(() {
        _maxLevel = math.max(lastLevel, highestCompleted);
      });
    } on Exception {
      // Progression display is best-effort.
    }
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Réinitialiser les scores',
          style: TextStyle(color: zipLight),
        ),
        content: const Text(
          'Tous les temps enregistrés et votre progression seront définitivement supprimés. Recommencer à zéro ?',
        ),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: zipError, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: zipError),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Réinitialiser',
              style: TextStyle(color: zipLight),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) await _resetScores();
  }

  Future<void> _resetScores() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys().toList()) {
        if (key.startsWith('level_times_') || key == 'last_level') {
          await prefs.remove(key);
        }
      }
    } on Exception {
      // Continue with the local reset even if persistence fails.
    }
    if (!mounted) return;
    setState(() {
      _times.clear();
      _maxLevel = 1;
    });
  }

  void _showLevelTimes(BuildContext context, int level, List<int> times) {
    final sorted = [...times]..sort();
    final best = sorted.first;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Niveau $level'),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: zipMint, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${times.length} réussite${times.length == 1 ? '' : 's'}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            for (final time in sorted)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  formatTime(time),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: time == best
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: time == best ? zipMint : zipLight,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final levels = _times.keys.toList()..sort();
    final completedCount = levels.length;
    final ratio = _maxLevel <= 0
        ? 0.0
        : (completedCount / _maxLevel).clamp(0.0, 1.0);
    final percent = (ratio * 100).round();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Temps réalisés'),
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt),
            tooltip: 'Réinitialiser les scores',
            onPressed: _confirmReset,
          ),
        ],
      ),
      body: levels.isEmpty
          ? const Center(
              child: Text('Terminez un niveau pour enregistrer votre temps.'),
            )
          : Column(
              children: [
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  elevation: 0,
                  color: zipPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: zipAccent.withValues(alpha: 0.6)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.insights,
                              color: zipMint,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Progression globale',
                                style: TextStyle(
                                  fontFamily: 'Fredoka',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            Text(
                              '$completedCount / $_maxLevel — $percent %',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: zipMint,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 8,
                            backgroundColor: zipAccent.withValues(alpha: 0.25),
                            valueColor: const AlwaysStoppedAnimation(zipMint),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: levels.length,
                    itemBuilder: (context, index) {
                      final level = levels[index];
                      final times = _times[level]!;
                      final best = times.reduce(math.min);
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            '$level',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text('Niveau $level'),
                        subtitle: Text(
                          '${times.length} réussite${times.length == 1 ? '' : 's'}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.emoji_events,
                              color: zipMint,
                              size: 20,
                            ),
                            const SizedBox(width: 4),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 70), // Ajuste cette valeur selon la taille de ta police
                              child: Text(
                                formatTime(best),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton(
                              icon: const Icon(
                                Icons.replay,
                                color: Colors.white,
                              ),
                              tooltip: 'Rejouer le niveau $level',
                              style: IconButton.styleFrom(
                                side: BorderSide(color: zipAccentLight),
                                foregroundColor: Colors.white,
                                backgroundColor: zipBackground,
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ZipGameScreen(
                                      initialLevelNumber: level,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        onTap: () => _showLevelTimes(context, level, times),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
