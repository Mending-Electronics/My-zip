import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_theme.dart';
import '../services/app_version_widget.dart';
import 'game_screen.dart';

/// Welcome screen shown at launch. The play button resumes the player's
/// last reached level (persisted by [ZipGameScreen]).
class ZipHomePage extends StatefulWidget {
  const ZipHomePage({super.key});

  @override
  State<ZipHomePage> createState() => _ZipHomePageState();
}

class _ZipHomePageState extends State<ZipHomePage> {
  int _lastLevel = 1;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadLastLevel();
  }

  Future<void> _loadLastLevel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _lastLevel = prefs.getInt('last_level') ?? 1;
        _loaded = true;
      });
    } on Exception {
      if (mounted) setState(() => _loaded = true);
    }
  }

  void _play() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ZipGameScreen(initialLevelNumber: _lastLevel),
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
                    _lastLevel > 1 ? 'Jouer — Niveau $_lastLevel' : 'Jouer',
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
