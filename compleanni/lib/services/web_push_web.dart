import 'dart:convert';
import 'dart:js_interop';

import '../models/compleanno.dart';

// Funzioni esposte da web/web_push.js.
@JS('compleanniPushSupporto')
external bool _supporto();

@JS('compleanniPushStato')
external JSPromise<JSString> _stato();

@JS('compleanniPushAttiva')
external JSPromise<JSString> _attiva();

@JS('compleanniPushSincronizza')
external JSPromise<JSString> _sincronizza(JSString compleanni);

@JS('compleanniPushDisattiva')
external JSPromise<JSString> _disattiva();

bool webPushSupportato() {
  try {
    return _supporto();
  } catch (_) {
    return false;
  }
}

Future<String> webPushStato() async {
  if (!webPushSupportato()) {
    return 'non-supportato';
  }
  try {
    return (await _stato().toDart).toDart;
  } catch (_) {
    return 'errore';
  }
}

Future<String> webPushAttiva() async {
  try {
    return (await _attiva().toDart).toDart;
  } catch (_) {
    return 'errore';
  }
}

Future<String> webPushSincronizza(List<Compleanno> compleanni) async {
  try {
    final dati = compleanni
        .where((c) => c.notificaApp && c.promemoriaMinuti >= 0)
        .map(
          (c) => <String, dynamic>{
            'id': c.id,
            'nome': c.nome,
            'giorno': c.giorno,
            'mese': c.mese,
            'anno': c.anno,
            'notificaApp': c.notificaApp,
            'promemoriaMinuti': c.promemoriaMinuti,
            'oraNotifica': c.oraNotifica,
            'minutoNotifica': c.minutoNotifica,
          },
        )
        .toList();
    return (await _sincronizza(jsonEncode(dati).toJS).toDart).toDart;
  } catch (_) {
    return 'errore';
  }
}

Future<String> webPushDisattiva() async {
  try {
    return (await _disattiva().toDart).toDart;
  } catch (_) {
    return 'errore';
  }
}
