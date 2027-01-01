import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_theme.dart';
import '../services/app_version_widget.dart';
import 'game_screen.dart';

/// Welcome screen shown at launch. The play button opens the first level not
/// completed yet (highest recorded level + 1).
class ZipHomePage extends StatefulWidget {
  const ZipHomePage({super.key});

  @override
  State<ZipHomePage> createState() => _ZipHomePageState();
}

class _ZipHomePageState extends State<ZipHomePage> {
  int _nextLevel = 1;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadNextLevel();
  }

  /// The play button targets the first level not completed yet: the highest
  /// level with a recorded time, plus one (level 1 when nothing is finished).
  Future<void> _loadNextLevel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var highestCompleted = 0;
      for (final key in prefs.getKeys()) {
        if (!key.startsWith('level_times_')) continue;
        final level = int.tryParse(key.substring('level_times_'.length));
        final times = prefs.getStringList(key) ?? const <String>[];
        if (level != null && level > 0 && times.isNotEmpty) {
          highestCompleted = math.max(highestCompleted, level);
        }
      }
      if (!mounted) return;
      setState(() {
        _nextLevel = highestCompleted + 1;
        _loaded = true;
      });
    } on Exception {
      if (mounted) setState(() => _loaded = true);
    }
  }

  void _play() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ZipGameScreen(initialLevelNumber: _nextLevel),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: zipBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 56,
                  backgroundColor: zipPrimary,
                  child: ClipOval(
                    child: Image.asset(
                      'assets/icons/favicon.png',
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'My ZIP',
                  style: TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 44,
                    fontWeight: FontWeight.w600,
                    color: zipLight,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Reliez les chiffres dans l’ordre en remplissant la grille.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: zipLight.withValues(alpha: 0.75)),
                ),
                const SizedBox(height: 40),
                FilledButton.icon(
                  onPressed: _loaded ? _play : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: zipMint,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 36,
                      vertical: 16,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Fredoka',
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    _nextLevel > 1
                        ? 'Jouer — Niveau $_nextLevel'
                        : 'Jouer',
                  ),
                ),
                const SizedBox(height: 32),
                const AppVersionWidget(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
