import 'package:material_ui/material_ui.dart';

/// Small icon + label row used for the chrono / record / checkpoints stats.
class Statistic extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const Statistic({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Text(label),
      ],
    );
  }
}
