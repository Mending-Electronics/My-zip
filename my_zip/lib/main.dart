import 'package:material_ui/material_ui.dart';

import 'app/app_theme.dart';
import 'screens/home_page.dart';

void main() {
  runApp(const ZipGameApp());
}

/// Application root: wires the theme and the home screen together.
class ZipGameApp extends StatelessWidget {
  const ZipGameApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My ZIP',
      debugShowCheckedModeBanner: false,
      theme: zipTheme,
      home: const ZipHomePage(),
    );
  }
}
