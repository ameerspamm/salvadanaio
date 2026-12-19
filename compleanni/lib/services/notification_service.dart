import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../models/compleanno.dart';

/// Notifiche locali annuali inviate direttamente dall'app.
///
/// Su Android e iOS ogni compleanno con [Compleanno.notificaApp] attivo ha
/// una notifica programmata per il giorno scelto alle 9:00. Sul web le
/// notifiche non sono disponibili: i metodi non fanno nulla.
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
