import 'package:flutter/material.dart';

/// Tema caldo e festoso dell'app.
class AppTheme {
  const AppTheme._();

  static const Color corallo = Color(0xFFE85D75);
  static const Color arancio = Color(0xFFF59E5B);
  static const Color crema = Color(0xFFFFF8F3);

  static ThemeData get chiaro => _tema(Brightness.light);

  static ThemeData get scuro => _tema(Brightness.dark);

  static ThemeData _tema(Brightness luminosita) {
    final schema = ColorScheme.fromSeed(
      seedColor: corallo,
      brightness: luminosita,
    );
    final sfondo =
        luminosita == Brightness.light ? crema : const Color(0xFF171214);

    return ThemeData(
      useMaterial3: true,
      colorScheme: schema,
      scaffoldBackgroundColor: sfondo,
      appBarTheme: AppBarTheme(
        backgroundColor: sfondo,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: schema.onSurface,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: luminosita == Brightness.light
            ? Colors.white
            : schema.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: schema.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: schema.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: schema.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
