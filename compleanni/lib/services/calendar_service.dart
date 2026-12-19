import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import 'ics_builder.dart';
import 'ics_download_stub.dart'
    if (dart.library.js_interop) 'ics_download_web.dart' as download;

/// Errore leggibile relativo al calendario del telefono.
class CalendarException implements Exception {
  const CalendarException(this.messaggio);

  final String messaggio;

  @override
  String toString() => messaggio;
}

/// Un calendario scrivibile presente sul telefono.
class CalendarioTelefono {
  const CalendarioTelefono({
    required this.id,
    required this.nome,
    required this.account,
    required this.colore,
    this.primario = false,
  });

  final String id;
  final String nome;
  final String account;
  final int colore;
  final bool primario;

  String get etichetta {
    if (account.trim().isEmpty) {
      return nome;
    }
    return '$nome · $account';
  }

  factory CalendarioTelefono.fromMap(Map<Object?, Object?> map) {
    return CalendarioTelefono(
      id: map['id']?.toString() ?? '',
      nome: map['name']?.toString() ?? 'Calendario',
      account: map['account']?.toString() ?? '',
      colore: (map['color'] as num?)?.toInt() ?? 0xFFE85D75,
      primario: map['isPrimary'] == true,
    );
  }
}

/// Ponte con Android Calendar e Apple Calendar per creare eventi ricorrenti.
///
/// Sul web non esiste un calendario di sistema accessibile: in quel caso
/// l'app prepara un file `.ics` che l'utente apre nel Calendario di iPhone.
class CalendarService {
  CalendarService({MethodChannel? canale})
      : _canale =
            canale ?? const MethodChannel('com.khalifa.compleanni/calendar');

  final MethodChannel _canale;

  /// Vero quando l'app gira nel browser (versione web).
  bool get isWeb => kIsWeb;

  Future<bool> haPermesso() async {
    if (kIsWeb) {
      return true;
    }
    return _esegui(() async {
      final risultato = await _canale.invokeMethod<bool>('hasPermission');
      return risultato ?? false;
    });
  }

  Future<bool> richiediPermesso() async {
    if (kIsWeb) {
      return true;
    }
    return _esegui(() async {
      final risultato = await _canale.invokeMethod<bool>('requestPermission');
      return risultato ?? false;
    });
  }

  Future<List<CalendarioTelefono>> calendari() async {
    if (kIsWeb) {
      return const <CalendarioTelefono>[
        CalendarioTelefono(
          id: 'ics',
          nome: 'Calendario del telefono',
          account: 'file .ics',
          colore: 0xFFE85D75,
          primario: true,
        ),
      ];
    }
    return _esegui(() async {
      final risultato =
          await _canale.invokeListMethod<dynamic>('listCalendars');
      if (risultato == null) {
        return <CalendarioTelefono>[];
      }
      final calendari = risultato
          .map(
            (elemento) => CalendarioTelefono.fromMap(
              elemento as Map<Object?, Object?>,
            ),
          )
          .where((calendario) => calendario.id.isNotEmpty)
          .toList();

      calendari.sort((a, b) {
        if (a.primario != b.primario) {
          return a.primario ? -1 : 1;
        }
        return a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
      });
      return calendari;
    });
  }

  Future<String> aggiungiCompleanno({
    required String nome,
    required int giorno,
    required int mese,
    required int? anno,
    required String note,
    required int promemoriaMinuti,
    required String calendarId,
    String? uid,
  }) async {
    if (kIsWeb) {
      final contenuto = costruisciIcs(
        nome: nome,
        giorno: giorno,
        mese: mese,
        anno: anno,
        note: note,
        promemoriaMinuti: promemoriaMinuti,
        uid: uid,
      );
      try {
        download.scaricaFileIcs(contenuto, nomeFileIcs(nome));
      } catch (_) {
        throw const CalendarException(
          'Il browser ha bloccato il download del file .ics. '
          'Riprova e consenti i download per questo sito.',
        );
      }
      return 'ics-${DateTime.now().millisecondsSinceEpoch}';
    }

    return _esegui(() async {
      final risultato = await _canale.invokeMethod<dynamic>('addBirthday', {
        'name': nome,
        'day': giorno,
        'month': mese,
        'year': anno,
        'note': note,
        'reminderMinutes': promemoriaMinuti,
        'calendarId': calendarId,
      });
      if (risultato is String && risultato.isNotEmpty) {
        return risultato;
      }
      if (risultato is num) {
        return risultato.toString();
      }
      throw const CalendarException(
        'Il calendario non ha restituito l\'evento creato.',
      );
    });
  }

  Future<void> eliminaEvento(String eventId) async {
    if (kIsWeb) {
      // Il file .ics è già stato importato nel calendario: non c'è nulla da
      // rimuovere da qui.
      return;
    }
    return _esegui(() async {
      await _canale.invokeMethod<dynamic>('deleteEvent', {
        'eventId': eventId,
      });
    });
  }

  Future<T> _esegui<T>(Future<T> Function() azione) async {
    try {
      return await azione();
    } on CalendarException {
      rethrow;
    } on PlatformException catch (errore) {
      throw CalendarException(
        errore.message?.trim().isNotEmpty == true
            ? errore.message!.trim()
            : 'Il calendario del telefono ha restituito un errore.',
      );
    } on MissingPluginException {
      throw const CalendarException(
        'Il calendario non è disponibile su questo dispositivo.',
      );
    }
  }
}
