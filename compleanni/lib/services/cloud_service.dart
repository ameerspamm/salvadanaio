import 'dart:convert';

import '../models/compleanno.dart';
import 'cloud_auth_stub.dart'
    if (dart.library.js_interop) 'cloud_auth_web.dart'
    if (dart.library.io) 'cloud_auth_io.dart' as auth;

/// Utente collegato al cloud.
class CloudUtente {
  const CloudUtente({required this.email, required this.fornitore});

  final String email;
  final String fornitore;
}

/// Stato dell'accesso letto dal browser.
class CloudStato {
  const CloudStato({
    this.connesso = false,
    this.email,
    this.fornitore,
    this.erroreAccesso,
    this.appenaAcceduto = false,
  });

  final bool connesso;
  final String? email;
  final String? fornitore;
  final String? erroreAccesso;
  final bool appenaAcceduto;
}

/// Risultato del download dei compleanni dal cloud.
class CloudScarica {
  const CloudScarica({required this.ok, this.compleanni, this.errore});

  final bool ok;
  final List<Compleanno>? compleanni;
  final String? errore;
}

/// Account e backup cloud dei compleanni (solo versione web).
class CloudService {
  bool get supportato => auth.authSupportato();

  Future<CloudStato> stato() async {
    if (!supportato) {
      return const CloudStato();
    }
    final dati = await auth.authStato();
    final email = dati['email'];
    final fornitore = dati['fornitore'];
    return CloudStato(
      connesso: dati['connesso'] == true && email is String,
      email: email is String ? email : null,
      fornitore: fornitore is String ? fornitore : null,
      erroreAccesso: dati['erroreAccesso'] is String
          ? dati['erroreAccesso'] as String
          : null,
      appenaAcceduto: dati['appenaAcceduto'] == true,
    );
  }

  Future<String?> accediConGoogle() async {
    if (!supportato) {
      return 'non-supportato';
    }
    return _errore(await auth.authAccediGoogle());
  }

  Future<String?> registra(String email, String password) async {
    if (!supportato) {
      return 'non-supportato';
    }
    return _errore(await auth.authRegistra(email, password));
  }

  Future<String?> accediConEmail(String email, String password) async {
    if (!supportato) {
      return 'non-supportato';
    }
    return _errore(await auth.authAccediEmail(email, password));
  }

  Future<String?> esci() async {
    if (!supportato) {
      return null;
    }
    return _errore(await auth.authEsci());
  }

  Future<CloudScarica> scarica() async {
    if (!supportato) {
      return const CloudScarica(ok: false, errore: 'non-supportato');
    }
    final risposta = await auth.authScarica();
    if (risposta['ok'] != true) {
      return CloudScarica(
        ok: false,
        errore: _errore(risposta) ?? 'errore',
      );
    }
    final grezzo = risposta['compleanni'];
    final compleanni = <Compleanno>[];
    if (grezzo is List) {
      for (final voce in grezzo) {
        if (voce is Map) {
          try {
            compleanni.add(
              Compleanno.fromJson(Map<String, dynamic>.from(voce)),
            );
          } catch (_) {
            // Voce non valida: si ignora.
          }
        }
      }
    }
    return CloudScarica(ok: true, compleanni: compleanni);
  }

  Future<String?> salva(List<Compleanno> compleanni) async {
    if (!supportato) {
      return 'non-supportato';
    }
    final dati = jsonEncode(
      compleanni.map((compleanno) => compleanno.toJson()).toList(),
    );
    return _errore(await auth.authSalva(dati));
  }

  String? _errore(Map<String, dynamic> risposta) {
    if (risposta['ok'] == true) {
      return null;
    }
    final errore = risposta['errore'];
    return errore is String ? errore : 'errore';
  }

  /// Unisce l'elenco locale con quello del cloud.
  ///
  /// I dati condivisi (nome, data, note, notifiche) vengono dal cloud.
  /// I riferimenti al calendario restano quelli locali del telefono.
  static List<Compleanno> unisci(
    List<Compleanno> locale,
    List<Compleanno> cloud,
  ) {
    final perId = <String, Compleanno>{};
    for (final elemento in cloud) {
      perId[elemento.id] = elemento;
    }
    for (final elemento in locale) {
      final delCloud = perId[elemento.id];
      if (delCloud == null) {
        perId[elemento.id] = elemento;
        continue;
      }
      perId[elemento.id] = Compleanno(
        id: delCloud.id,
        nome: delCloud.nome,
        giorno: delCloud.giorno,
        mese: delCloud.mese,
        anno: delCloud.anno,
        note: delCloud.note,
        promemoriaMinuti: delCloud.promemoriaMinuti,
        notificaApp: delCloud.notificaApp,
        oraNotifica: delCloud.oraNotifica,
        minutoNotifica: delCloud.minutoNotifica,
        calendarId: elemento.calendarId,
        eventId: elemento.eventId,
      );
    }
    return perId.values.toList();
  }
}
