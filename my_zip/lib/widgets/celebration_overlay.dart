import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';

/// Decoder required for local .lottie (dotLottie) files — same logic as the
/// working animation tester.
Future<LottieComposition?> _dotLottieDecoder(List<int> bytes) {
  return LottieComposition.decodeZip(
    bytes,
    filePicker: (files) {
      final animations = files
          .where(
            (f) =>
                f.name.endsWith('.json') && !f.name.endsWith('manifest.json'),
          )
          .toList();
      if (animations.isEmpty) return files.first;
      return animations.firstWhere(
        (f) => f.name.contains('animations/'),
        orElse: () => animations.first,
      );
    },
  );
}

/// Full-screen celebration shown when a level is won: confetti plus a
/// centerpiece animation (trophy for a record, otherwise an animal matching
/// the player's speed). [onFinished] fires once every animation has played.
class CelebrationOverlay extends StatefulWidget {
  final bool isRecord;
  final int elapsedSeconds;
  final VoidCallback onFinished;

  const CelebrationOverlay({
    super.key,
    required this.isRecord,
    required this.elapsedSeconds,
    required this.onFinished,
  });

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<CelebrationOverlay> {
  bool _confettiLoaded = false;
  bool _centerLoaded = false;
  Duration _confettiDuration = Duration.zero;
  Duration _centerDuration = Duration.zero;
  Timer? _timer;
  bool _finished = false;
  final AudioPlayer _audioPlayer = AudioPlayer();

  /// Centerpiece animation: trophy only for a real record, otherwise an
  /// animal reflecting the player's speed.
  String get _centerpieceAsset {
    if (widget.isRecord) return 'assets/lottie/Trophy.lottie';
    if (widget.elapsedSeconds < 10) return 'assets/lottie/Cheetah.lottie';
    if (widget.elapsedSeconds < 20) return 'assets/lottie/Rabbit.lottie';
    if (widget.elapsedSeconds < 30) return 'assets/lottie/Turtle.lottie';
    return 'assets/lottie/Snail.lottie';
  }

  String get _centerpieceLabel {
    if (widget.isRecord) return 'Nouveau record';
    if (widget.elapsedSeconds < 10) return 'Excellent';
    if (widget.elapsedSeconds < 20) return 'Très bien';
    if (widget.elapsedSeconds < 30) return 'Bravo';
    return 'Terminé';
  }

  void _onConfettiLoaded(LottieComposition composition) {
    _confettiDuration = composition.duration;
    _confettiLoaded = true;
    _scheduleFinish();
  }

  void _onCenterLoaded(LottieComposition composition) {
    _centerDuration = composition.duration;
    _centerLoaded = true;
    _scheduleFinish();
  }

  /// Waits until every animation has fully played, then notifies the parent.
  /// The modal is shown only once the celebrations are over.
  void _scheduleFinish() {
    if (_finished || _timer != null) return;
    if (!_confettiLoaded || !_centerLoaded) return;
    final delay = _centerDuration > _confettiDuration
        ? _centerDuration
        : _confettiDuration;
    _timer = Timer(delay, _finish);
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onFinished();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_playSuccessSound());
  }

  Future<void> _playSuccessSound() async {
    try {
      await _audioPlayer.play(
        AssetSource('sounds/sound_success_01.mp3'),
      );
    } catch (_) {
      // Audio is best-effort: never block the celebration on playback errors.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Lottie.asset(
            'assets/lottie/Confetti.lottie',
            decoder: _dotLottieDecoder,
            repeat: false,
            fit: BoxFit.cover,
            onLoaded: _onConfettiLoaded,
          ),
        ),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Lottie.asset(
                _centerpieceAsset,
                decoder: _dotLottieDecoder,
                repeat: !widget.isRecord,
                width: 280,
                height: 280,
                fit: BoxFit.contain,
                onLoaded: _onCenterLoaded,
              ),
              const SizedBox(height: 150),
              Text(
                _centerpieceLabel,
                style: const TextStyle(
                  fontFamily: 'Fredoka',
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: zipMint,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
