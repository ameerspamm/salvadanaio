import 'package:flutter/material.dart';

/// Colori e temi condivisi dall'app.
class AppTheme {
  const AppTheme._();

  /// Verde usato per le entrate.
  static const Color entrata = Color(0xFF2E7D32);

  /// Rosso usato per le uscite e per le azioni distruttive.
  static const Color uscita = Color(0xFFC62828);

  /// Colori selezionabili per i salvadanai.
  static const List<int> coloriSalvadanaio = <int>[
    0xFF2E7D32,
    0xFF00796B,
    0xFF1565C0,
    0xFF6A1B9A,
    0xFFEF6C00,
    0xFFC62828,
    0xFF00838F,
    0xFFAD1457,
  ];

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
