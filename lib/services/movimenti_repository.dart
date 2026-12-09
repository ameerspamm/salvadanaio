import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/movimento.dart';

/// Salva e carica i movimenti in modo permanente sul telefono
/// usando [SharedPreferences] (serializzati in JSON).
class MovimentiRepository {
  MovimentiRepository._(this._preferenze);

  static const String _chiave = 'salvadanaio.movimenti.v1';

  final SharedPreferences _preferenze;

  static Future<MovimentiRepository> crea() async {
    final preferenze = await SharedPreferences.getInstance();
    return MovimentiRepository._(preferenze);
  }

  /// Restituisce i movimenti dal più recente al più vecchio.
  List<Movimento> carica() {
    final grezzo = _preferenze.getString(_chiave);
    if (grezzo == null || grezzo.isEmpty) {
      return <Movimento>[];
    }

    try {
      final elenco = jsonDecode(grezzo) as List<dynamic>;
      final movimenti = elenco
          .map(
            (elemento) => Movimento.fromJson(
              Map<String, dynamic>.from(elemento as Map<dynamic, dynamic>),
            ),
          )
          .toList();
      movimenti.sort((a, b) => b.data.compareTo(a.data));
      return movimenti;
    } catch (_) {
      return <Movimento>[];
    }
  }

  Future<void> salva(List<Movimento> movimenti) async {
    final dati = jsonEncode(
      movimenti.map((movimento) => movimento.toJson()).toList(),
    );
    await _preferenze.setString(_chiave, dati);
  }
}
