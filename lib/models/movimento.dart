import 'package:flutter/foundation.dart';

/// Un singolo movimento: entrata o uscita, appartenente a un salvadanaio.
@immutable
class Movimento {
  const Movimento({
    required this.id,
    required this.importo,
    required this.motivo,
    required this.data,
    required this.isEntrata,
    this.salvadanaioId = '',
  });

  final String id;

  /// Importo sempre positivo: il segno è dato da [isEntrata].
  final double importo;

  final String motivo;
  final DateTime data;
  final bool isEntrata;

  /// Id del salvadanaio a cui appartiene il movimento.
  final String salvadanaioId;

  /// Importo con il segno corretto (+ entrate, - uscite).
  double get importoConSegno => isEntrata ? importo : -importo;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'importo': importo,
      'motivo': motivo,
      'data': data.toIso8601String(),
      'isEntrata': isEntrata,
      'salvadanaioId': salvadanaioId,
    };
  }

  factory Movimento.fromJson(Map<String, dynamic> json) {
    return Movimento(
      id: json['id'] as String,
      importo: (json['importo'] as num).toDouble(),
      motivo: json['motivo'] as String,
      data: DateTime.parse(json['data'] as String),
      isEntrata: json['isEntrata'] as bool,
      // Assente nei dati della versione 1 (migrazione automatica).
      salvadanaioId: (json['salvadanaioId'] as String?) ?? '',
    );
  }
}
