import 'package:flutter/material.dart';

/// Colori e temi condivisi dall'app.
class AppTheme {
  const AppTheme._();

  /// Verde usato per le entrate.
  static const Color entrata = Color(0xFF2E7D32);

  /// Rosso usato per le uscite e per le azioni distruttive.
  static const Color uscita = Color(0xFFC62828);

  static const Color _seme = Color(0xFF00796B);

  static ThemeData get chiaro => _tema(Brightness.light);

  static ThemeData get scuro => _tema(Brightness.dark);

  static ThemeData _tema(Brightness luminosita) {
    final schema = ColorScheme.fromSeed(
      seedColor: _seme,
      brightness: luminosita,
    );

    return ThemeData(
      colorScheme: schema,
      scaffoldBackgroundColor: schema.surface,
    );
  }
}
