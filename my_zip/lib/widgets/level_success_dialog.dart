import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';

/// Success modal shown after the celebration overlay: displays the final
/// time, a pausable 5-second countdown to the next level, and buttons to
/// replay or skip ahead.
class LevelSuccessDialog extends StatefulWidget {
  final String timeLabel;
  final VoidCallback onGo;
  final VoidCallback onReplay;

  const LevelSuccessDialog({
    super.key,
    required this.timeLabel,
    required this.onGo,
    required this.onReplay,
  });

  @override
  State<LevelSuccessDialog> createState() => _LevelSuccessDialogState();
}

class _LevelSuccessDialogState extends State<LevelSuccessDialog> {
  int _countdown = 5;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _countdown--);
      if (_countdown <= 0) _go();
    });
  }

  /// Stops the auto-advance countdown and closes the modal, leaving the
  /// player on the completed level.
  void _stop() {
    _timer?.cancel();
    Navigator.of(context).pop();
  }

  void _go() {
    _timer?.cancel();
    widget.onGo();
  }

  void _replay() {
    _timer?.cancel();
    widget.onReplay();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Niveau réussi !', textAlign: TextAlign.center),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: zipMint, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Temps : ${widget.timeLabel}'),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.hourglass_top, color: zipAccent, size: 20),
              const SizedBox(width: 8),
              Text('Niveau suivant dans $_countdown s'),
              const SizedBox(width: 8),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _stop,
                style: IconButton.styleFrom(
                  backgroundColor: zipError,
                  foregroundColor: zipLight,
                ),
                icon: const Icon(Icons.stop),
                tooltip: 'Arrêter',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            children: [
              OutlinedButton.icon(
                onPressed: _replay,
                icon: const Icon(Icons.replay),
                label: const Text('Rejouer'),
              ),
              FilledButton.icon(
                onPressed: _go,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: zipMint, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  backgroundColor: zipMint,
                  foregroundColor: Colors.white,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                label: const Text('Go !'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
