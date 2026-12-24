import 'dart:convert';
import 'dart:js_interop';

// Funzioni esposte da web/auth.js.
@JS('compleanniAuthStato')
external JSPromise<JSString> _stato();

@JS('compleanniAuthAccediGoogle')
external JSPromise<JSString> _accediGoogle();

@JS('compleanniAuthRegistra')
external JSPromise<JSString> _registra(JSString email, JSString password);

@JS('compleanniAuthAccediEmail')
external JSPromise<JSString> _accediEmail(JSString email, JSString password);

@JS('compleanniAuthEsci')
external JSPromise<JSString> _esci();

@JS('compleanniAuthScarica')
external JSPromise<JSString> _scarica();

@JS('compleanniAuthSalva')
external JSPromise<JSString> _salva(JSString compleanni);

/// Il cloud è disponibile nella versione web.
bool authSupportato() => true;

Map<String, dynamic> _decodifica(JSString valore) {
  try {
    final decodificato = jsonDecode(valore.toDart);
    if (decodificato is Map) {
      return Map<String, dynamic>.from(decodificato);
    }
  } catch (_) {
    // Risposta non valida.
  }
  return <String, dynamic>{};
}

Future<Map<String, dynamic>> authStato() async {
  try {
    return _decodifica(await _stato().toDart);
  } catch (_) {
    return <String, dynamic>{'connesso': false};
  }
}

Future<Map<String, dynamic>> authAccediGoogle() async {
  try {
    return _decodifica(await _accediGoogle().toDart);
  } catch (_) {
    return <String, dynamic>{'ok': false, 'errore': 'errore'};
  }
}

Future<Map<String, dynamic>> authRegistra(String email, String password) async {
  try {
    return _decodifica(await _registra(email.toJS, password.toJS).toDart);
  } catch (_) {
    return <String, dynamic>{'ok': false, 'errore': 'errore'};
  }
}

Future<Map<String, dynamic>> authAccediEmail(
  String email,
  String password,
) async {
  try {
    return _decodifica(await _accediEmail(email.toJS, password.toJS).toDart);
  } catch (_) {
    return <String, dynamic>{'ok': false, 'errore': 'errore'};
  }
}

Future<Map<String, dynamic>> authEsci() async {
  try {
    return _decodifica(await _esci().toDart);
  } catch (_) {
    return <String, dynamic>{'ok': true};
  }
}

Future<Map<String, dynamic>> authScarica() async {
  try {
    return _decodifica(await _scarica().toDart);
  } catch (_) {
    return <String, dynamic>{'ok': false, 'errore': 'errore'};
  }
}

Future<Map<String, dynamic>> authSalva(String compleanniJson) async {
  try {
    return _decodifica(await _salva(compleanniJson.toJS).toDart);
  } catch (_) {
    return <String, dynamic>{'ok': false, 'errore': 'errore'};
  }
}
