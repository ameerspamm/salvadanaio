import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../models/compleanno.dart';
import 'web_push_stub.dart'
    if (dart.library.js_interop) 'web_push_web.dart' as webpush;

/// Notifiche annuali dei compleanni.
///
/// Su Android e iOS ogni compleanno con [Compleanno.notificaApp] attivo ha
/// una notifica programmata per il giorno e l'orario scelti. Sul web si
/// usano le notifiche push del browser (vedi `web/web_push.js` e il Worker
/// in `push_worker/`): i metodi `*NotificheWeb` parlano con quel sistema.
class NotificationService {
  NotificationService({MethodChannel? canale})
      : _canale =
            canale ?? const MethodChannel('com.khalifa.compleanni/notifications');

  final MethodChannel _canale;

  /// Vero quando l'app gira nel browser (versione web).
  bool get isWeb => kIsWeb;

  Future<bool> haPermesso() async {
    if (kIsWeb) {
      return false;
    }
    try {
      final risultato = await _canale.invokeMethod<bool>('hasPermission');
      return risultato ?? false;
    } on MissingPluginException {
      // Piattaforma senza il ponte delle notifiche (es. test).
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> richiediPermesso() async {
    if (kIsWeb) {
      return false;
    }
    try {
      final risultato = await _canale.invokeMethod<bool>('requestPermission');
      return risultato ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Programma (o riprogramma) la notifica annuale del compleanno.
  ///
  /// Se la notifica non è attiva o il promemoria è disattivato, la
  /// notifica precedente viene rimossa.
  Future<void> programma(Compleanno compleanno) async {
    if (kIsWeb) {
      return;
    }
    if (!compleanno.notificaApp || compleanno.promemoriaMinuti < 0) {
      await annulla(compleanno.id);
      return;
    }
    try {
      await _canale.invokeMethod<dynamic>('scheduleBirthday', <String, dynamic>{
        'id': compleanno.id,
        'name': compleanno.nome,
        'day': compleanno.giorno,
        'month': compleanno.mese,
        'reminderMinutes': compleanno.promemoriaMinuti,
        'hour': compleanno.oraNotifica,
        'minute': compleanno.minutoNotifica,
      });
    } on MissingPluginException {
      // Piattaforma senza il ponte delle notifiche (es. test).
    } on PlatformException {
      // La notifica non è stata programmata: il compleanno resta salvato.
    }
  }

  /// Vero se il browser supporta le notifiche push.
  bool get supportoNotificheWeb => kIsWeb && webpush.webPushSupportato();

  /// Stato delle notifiche web: 'ok', 'non-attiva', 'non-installata',
  /// 'non-supportato', 'negato' o 'errore'.
  Future<String> statoNotificheWeb() async {
    if (!kIsWeb) {
      return 'non-supportato';
    }
    return webpush.webPushStato();
  }

  /// Chiede il permesso e attiva le notifiche push del browser.
  Future<String> attivaNotificheWeb() async {
    if (!kIsWeb) {
      return 'non-supportato';
    }
    return webpush.webPushAttiva();
  }

  /// Copia sottoscrizione ed elenco compleanni sul Worker che invia le push.
  Future<String> sincronizzaNotificheWeb(List<Compleanno> compleanni) async {
    if (!kIsWeb) {
      return 'non-supportato';
    }
    return webpush.webPushSincronizza(compleanni);
  }

  /// Cancella la notifica annuale del compleanno indicato.
  Future<void> annulla(String id) async {
    if (kIsWeb) {
      return;
    }
    try {
      await _canale.invokeMethod<dynamic>('cancelBirthday', <String, dynamic>{
        'id': id,
      });
    } on MissingPluginException {
      // Piattaforma senza il ponte delle notifiche (es. test).
    } on PlatformException {
      // Nessuna notifica da rimuovere.
    }
  }
}
