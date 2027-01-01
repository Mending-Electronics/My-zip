import 'package:material_ui/material_ui.dart';

const Color zipBackground = Color(0xFF201E43);
const Color zipPrimary = Color(0xFF134B70);
const Color zipAccent = Color(0xFF508C9B);
const Color zipAccentLight = Color(0xFF9CC7D0);
const Color zipLight = Color(0xFFEEEEEE);
const Color zipMint = Color(0xFF00DDB3);
const Color zipWarning = Color(0xFFFFA726);
const Color zipError = Color(0xFFE53935);

/// Debug-only features (e.g. the "Voir la solution" button) are enabled with
/// `flutter run -d chrome --dart-define=DEBUG=true`.
const bool zipDebugMode = bool.fromEnvironment('DEBUG');

ThemeData get zipTheme => ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: zipBackground,
  colorScheme: const ColorScheme.dark(
    primary: zipAccent,
    onPrimary: zipBackground,
    secondary: zipPrimary,
    onSecondary: zipLight,
    surface: zipBackground,
    onSurface: zipLight,
  ),
  textTheme: ThemeData.dark().textTheme.apply(
    fontFamily: 'Fredoka',
    bodyColor: zipLight,
    displayColor: zipLight,
  ),
  useMaterial3: true,
);
