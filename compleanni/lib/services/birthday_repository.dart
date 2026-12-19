import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/compleanno.dart';

/// Salvataggio locale dei compleanni.
class BirthdayRepository {
  BirthdayRepository(this._preferenze);

  static const String _chiave = 'compleanni.v1';

  final SharedPreferences _preferenze;

  List<Compleanno> carica() {
    final grezzo = _preferenze.getString(_chiave);
    if (grezzo == null || grezzo.isEmpty) {
      return <Compleanno>[];
    }

    try {
      final lista = jsonDecode(grezzo) as List<dynamic>;
      return lista
          .map(
            (elemento) => Compleanno.fromJson(
              Map<String, dynamic>.from(elemento as Map<dynamic, dynamic>),
            ),
          )
          .toList();
    } catch (_) {
      return <Compleanno>[];
    }
  }

  Future<void> salva(List<Compleanno> compleanni) async {
    await _preferenze.setString(
      _chiave,
      jsonEncode(compleanni.map((compleanno) => compleanno.toJson()).toList()),
    );
  }
}
