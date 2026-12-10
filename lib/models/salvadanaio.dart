import 'package:flutter/foundation.dart';

/// Un salvadanaio (un "gruppo" di movimenti), ad esempio "Risparmio" o
/// "Telefono".
@immutable
class Salvadanaio {
  const Salvadanaio({
    required this.id,
    required this.nome,
    required this.colore,
  });

  final String id;
  final String nome;

  /// Colore ARGB usato per l'icona e la scheda del salvadanaio.
  final int colore;

  Salvadanaio copiaCon({String? nome, int? colore}) {
    return Salvadanaio(
      id: id,
      nome: nome ?? this.nome,
      colore: colore ?? this.colore,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nome': nome,
      'colore': colore,
    };
  }

  factory Salvadanaio.fromJson(Map<String, dynamic> json) {
    return Salvadanaio(
      id: json['id'] as String,
      nome: json['nome'] as String,
      colore: (json['colore'] as num?)?.toInt() ?? 0xFF2E7D32,
    );
  }
}
