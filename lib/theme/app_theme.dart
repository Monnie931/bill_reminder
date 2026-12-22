import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color seed = Color(0xFF00897B);

  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF26A69A), Color(0xFF00695C), Color(0xFF004D40)],
  );

  static ThemeData get light => ThemeData(
        colorSchemeSeed: seed,
        useMaterial3: true,
        appBarTheme: const AppBarTheme(centerTitle: true),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );
}