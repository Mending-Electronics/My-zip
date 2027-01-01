import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';
import '../utils/format.dart';
import 'game_screen.dart';

/// Lists every completed level with its best time; tapping a level shows all
/// recorded attempts, and the replay button jumps straight into that level.
class LevelTimesPage extends StatelessWidget {
  final Map<int, List<int>> completedTimes;

  const LevelTimesPage({super.key, required this.completedTimes});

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
    final levels = completedTimes.keys.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Temps réalisés')),
      body: levels.isEmpty
          ? const Center(
              child: Text('Terminez un niveau pour enregistrer votre temps.'),
            )
          : ListView.builder(
              itemCount: levels.length,
              itemBuilder: (context, index) {
                final level = levels[index];
                final times = completedTimes[level]!;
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
                      const Icon(Icons.emoji_events, color: zipMint, size: 20),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 70,
                        ), // Ajuste cette valeur selon la taille de ta police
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
                        icon: const Icon(Icons.replay, color: Colors.white),
                        tooltip: 'Rejouer le niveau $level',
                        style: IconButton.styleFrom(backgroundColor: zipAccent),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ZipGameScreen(initialLevelNumber: level),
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
    );
  }
}
