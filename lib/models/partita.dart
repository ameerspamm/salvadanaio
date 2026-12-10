import 'package:flutter/foundation.dart';

/// Una partita arbitrata, con il relativo compenso e lo stato del pagamento.
@immutable
class Partita {
  const Partita({
    required this.id,
    required this.descrizione,
    required this.data,
    required this.compenso,
    required this.pagata,
  });

  final String id;

  /// Es. "Campionato U17 – Team A vs Team B".
  final String descrizione;

  final DateTime data;

  /// Compenso previsto per la partita (sempre positivo).
  final double compenso;

  /// True quando il compenso è già stato ricevuto.
  final bool pagata;

  Partita copiaCon({
    String? descrizione,
    DateTime? data,
    double? compenso,
    bool? pagata,
  }) {
    return Partita(
      id: id,
      descrizione: descrizione ?? this.descrizione,
      data: data ?? this.data,
      compenso: compenso ?? this.compenso,
      pagata: pagata ?? this.pagata,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'descrizione': descrizione,
      'data': data.toIso8601String(),
      'compenso': compenso,
      'pagata': pagata,
    };
  }

  factory Partita.fromJson(Map<String, dynamic> json) {
    return Partita(
      id: json['id'] as String,
      descrizione: json['descrizione'] as String,
      data: DateTime.parse(json['data'] as String),
      compenso: (json['compenso'] as num).toDouble(),
      pagata: json['pagata'] as bool? ?? false,
    );
  }
}
