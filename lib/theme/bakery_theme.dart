import 'package:material_ui/material_ui.dart';

/// Warm bakery palette: cream backgrounds, terracotta primary, brown text.
class BakeryTheme {
  static const Color cream = Color(0xFFFDF6EC);
  static const Color crust = Color(0xFFF9E4DA);
  static const Color terracotta = Color(0xFFE0916E);
  static const Color terracottaDark = Color(0xFF9B4F33);
  static const Color brown = Color(0xFF4A352A);
  static const Color brownSoft = Color(0xFF7A6455);
  static const Color green = Color(0xFF5B8C5A);
  static const Color red = Color(0xFFB23A2E);
  static const Color amber = Color(0xFFD99A2B);
  static const Color coal = Color(0xFF3A3A3B);

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: terracotta,
        primary: terracotta,
        surface: cream,
      ),
      scaffoldBackgroundColor: cream,
      fontFamily: 'Roboto',
    );
    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: cream,
        foregroundColor: brown,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: brown,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: terracotta,
          foregroundColor: Colors.white,
          minimumSize: const Size(88, 52),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: terracottaDark,
          minimumSize: const Size(88, 48),
          side: const BorderSide(color: terracotta),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: crust),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: crust),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: terracotta, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: crust),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: terracottaDark,
        unselectedItemColor: brownSoft,
        type: BottomNavigationBarType.fixed,
      ),
      dividerTheme: DividerThemeData(color: crust, thickness: 1),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
