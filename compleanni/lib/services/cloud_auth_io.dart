// Accesso e backup cloud per Android e iPhone.
//
// - Google: google_sign_in ottiene l'id_token; il Worker lo verifica.
// - Email e password: il telefono calcola PBKDF2 e manda solo il verifier.
// - La sessione (token firmato) resta nelle preferenze dell'app.

import 'dart:convert';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pbkdf2.dart';

const String _workerUrl = 'https://compleanni-push.ameerspamm.workers.dev';
const String _origine = 'https://ameerspamm.github.io';
const String _chiaveSessione = 'compleanni.cloud.sessione';
const int _iterazioniPredefinite = 210000;
const int _iterazioniNuoveRegistrazioni = 100000;

/// Il cloud è disponibile solo su Android e iPhone.
bool authSupportato() => Platform.isAndroid || Platform.isIOS;

Future<Map<String, dynamic>> _leggiSessione() async {
  try {
    final preferenze = await SharedPreferences.getInstance();
    final grezzo = preferenze.getString(_chiaveSessione);
    if (grezzo == null) {
      return <String, dynamic>{};
    }
    final dati = jsonDecode(grezzo);
    if (dati is Map &&
        dati['token'] is String &&
        dati['email'] is String) {
      return Map<String, dynamic>.from(dati);
    }
  } catch (_errore) {
    // Sessione non valida.
  }
  return <String, dynamic>{};
}

Future<void> _salvaSessione(Map<String, dynamic> risposta) async {
  if (risposta['ok'] != true) {
    return;
  }
  final utente = risposta['utente'];
  final token = risposta['token'];
  if (utente is! Map || token is! String) {
    return;
  }
  final email = utente['email'];
  if (email is! String) {
    return;
  }
  try {
    final preferenze = await SharedPreferences.getInstance();
    await preferenze.setString(
      _chiaveSessione,
      jsonEncode(<String, Object>{
        'token': token,
        'email': email,
        'fornitore': utente['fornitore'] is String
            ? utente['fornitore'] as String
            : 'email',
      }),
    );
  } catch (_errore) {
    // Preferenze non disponibili.
  }
}

Future<void> _dimenticaSessione() async {
  try {
    final preferenze = await SharedPreferences.getInstance();
    await preferenze.remove(_chiaveSessione);
  } catch (_errore) {
    // Niente da fare.
  }
}

Future<Map<String, dynamic>> _chiama(
  String percorso, {
  String metodo = 'GET',
  Map<String, String>? intestazioni,
  Object? corpo,
}) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20);
  try {
    final richiesta = await client.openUrl(
      metodo,
      Uri.parse(_workerUrl + percorso),
    );
    richiesta.headers.set('Origin', _origine);
    if (intestazioni != null) {
      intestazioni.forEach((nome, valore) => richiesta.headers.set(nome, valore));
    }
    if (corpo != null) {
      richiesta.headers.contentType = ContentType.json;
      richiesta.add(utf8.encode(jsonEncode(corpo)));
    }
    final risposta = await richiesta
        .close()
        .timeout(const Duration(seconds: 30));
    final testo = await risposta.transform(utf8.decoder).join();
    Object? decodificato;
    try {
      decodificato = jsonDecode(testo);
    } catch (_errore) {
      decodificato = null;
    }
    if (decodificato is! Map) {
      return <String, dynamic>{'ok': false, 'errore': 'risposta'};
    }
    final dati = Map<String, dynamic>.from(decodificato);
    if (risposta.statusCode < 200 || risposta.statusCode >= 300) {
      if (dati['ok'] != false) {
        return <String, dynamic>{'ok': false, 'errore': 'errore'};
      }
    }
    return dati;
  } catch (_errore) {
    return <String, dynamic>{'ok': false, 'errore': 'rete'};
  } finally {
    client.close(force: true);
  }
}

Future<Map<String, dynamic>> _postJson(
  String percorso,
  Object corpo,
) {
  return _chiama(percorso, metodo: 'POST', corpo: corpo);
}

String? _clientIdWeb;
String? _clientIdIos;

Future<Map<String, dynamic>> _configurazione() async {
  if (_clientIdWeb != null) {
    return <String, dynamic>{
      'ok': true,
      'googleClientId': _clientIdWeb,
      'googleClientIdIos': _clientIdIos ?? '',
    };
  }
  final risposta = await _chiama('/config');
  if (risposta['ok'] != true) {
    return risposta;
  }
  _clientIdWeb = risposta['googleClientId'] is String
      ? risposta['googleClientId'] as String
      : '';
  _clientIdIos = risposta['googleClientIdIos'] is String
      ? risposta['googleClientIdIos'] as String
      : '';
  return <String, dynamic>{
    'ok': true,
    'googleClientId': _clientIdWeb,
    'googleClientIdIos': _clientIdIos,
  };
}

Future<void>? _initGoogle;

Future<void> _inizializzaGoogle({
  String? clientId,
  required String serverClientId,
}) async {
  if (_initGoogle != null) {
    await _initGoogle;
    return;
  }
  final futuro = GoogleSignIn.instance.initialize(
    clientId: clientId,
    serverClientId: serverClientId,
  );
  _initGoogle = futuro;
  try {
    await futuro;
  } catch (_errore) {
    _initGoogle = null;
    rethrow;
  }
}

bool _emailValida(String email) {
  return email.length >= 3 &&
      email.length <= 254 &&
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
}

Future<Map<String, dynamic>> authStato() async {
  final sessione = await _leggiSessione();
  if (sessione.isEmpty) {
    return <String, dynamic>{
      'connesso': false,
      'email': null,
      'fornitore': null,
      'erroreAccesso': null,
      'appenaAcceduto': false,
    };
  }
  return <String, dynamic>{
    'connesso': true,
    'email': sessione['email'],
    'fornitore': sessione['fornitore'] ?? 'email',
    'erroreAccesso': null,
    'appenaAcceduto': false,
  };
}

Future<Map<String, dynamic>> authAccediGoogle() async {
  if (!authSupportato()) {
    return <String, dynamic>{'ok': false, 'errore': 'non-supportato'};
  }
  final config = await _configurazione();
  if (config['ok'] != true) {
    return config;
  }
  final serverClientId = config['googleClientId'] is String
      ? config['googleClientId'] as String
      : '';
  final iosId = config['googleClientIdIos'] is String
      ? config['googleClientIdIos'] as String
      : '';
  final clientId = Platform.isIOS && iosId.isNotEmpty ? iosId : null;
  if (serverClientId.isEmpty || (Platform.isIOS && clientId == null)) {
    return <String, dynamic>{'ok': false, 'errore': 'google-non-configurato'};
  }
  try {
    await _inizializzaGoogle(clientId: clientId, serverClientId: serverClientId);
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      return <String, dynamic>{'ok': false, 'errore': 'google'};
    }
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      return <String, dynamic>{'ok': false, 'errore': 'google'};
    }
    final risposta = await _postJson(
      '/accedi-google-nativo',
      <String, dynamic>{'idToken': idToken},
    );
    if (risposta['ok'] == true) {
      await _salvaSessione(risposta);
    }
    return risposta;
  } catch (errore) {
    if (errore is GoogleSignInException) {
      final codice = errore.code.name;
      if (codice == 'canceled' || codice == 'cancelled') {
        return <String, dynamic>{'ok': false, 'errore': 'annullato'};
      }
    }
    return <String, dynamic>{'ok': false, 'errore': 'google'};
  }
}

Future<Map<String, dynamic>> _accessoEmail(
  String email,
  String password, {
  required bool registrazione,
}) async {
  final emailPulita = email.trim().toLowerCase();
  if (!_emailValida(emailPulita)) {
    return <String, dynamic>{'ok': false, 'errore': 'email'};
  }
  if (registrazione) {
    if (password.length < 8) {
      return <String, dynamic>{'ok': false, 'errore': 'password'};
    }
  } else if (password.isEmpty) {
    return <String, dynamic>{'ok': false, 'errore': 'credenziali'};
  }
  final rispostaSale = await _postJson(
    '/sale',
    <String, dynamic>{'email': emailPulita},
  );
  if (rispostaSale['ok'] != true) {
    return rispostaSale;
  }
  final sale = rispostaSale['sale'];
  final iterazioniLette = rispostaSale['iterazioni'];
  if (sale is! String) {
    return <String, dynamic>{'ok': false, 'errore': 'risposta'};
  }
  final iterazioni = registrazione
      ? _iterazioniNuoveRegistrazioni
      : (iterazioniLette is num
          ? iterazioniLette.toInt()
          : _iterazioniPredefinite);
  String verifier;
  try {
    verifier = derivaVerifierPbkdf2(password, sale, iterazioni);
  } catch (_errore) {
    return <String, dynamic>{'ok': false, 'errore': 'crypto'};
  }
  final risposta = registrazione
      ? await _postJson('/registra', <String, dynamic>{
          'email': emailPulita,
          'sale': sale,
          'verifier': verifier,
          'iterazioni': iterazioni,
        })
      : await _postJson('/accedi-email', <String, dynamic>{
          'email': emailPulita,
          'verifier': verifier,
        });
  if (risposta['ok'] == true) {
    await _salvaSessione(risposta);
  }
  return risposta;
}

Future<Map<String, dynamic>> authRegistra(String email, String password) {
  return _accessoEmail(email, password, registrazione: true);
}

Future<Map<String, dynamic>> authAccediEmail(String email, String password) {
  return _accessoEmail(email, password, registrazione: false);
}

Future<Map<String, dynamic>> authEsci() async {
  await _dimenticaSessione();
  return <String, dynamic>{'ok': true};
}

Future<Map<String, dynamic>> authScarica() async {
  final sessione = await _leggiSessione();
  final token = sessione['token'];
  if (token is! String) {
    return <String, dynamic>{'ok': false, 'errore': 'non-connesso'};
  }
  final risposta = await _chiama(
    '/dati',
    intestazioni: <String, String>{'Authorization': 'Bearer $token'},
  );
  if (risposta['ok'] != true && risposta['errore'] == 'sessione') {
    await _dimenticaSessione();
  }
  return risposta;
}

Future<Map<String, dynamic>> authSalva(String compleanniJson) async {
  final sessione = await _leggiSessione();
  final token = sessione['token'];
  if (token is! String) {
    return <String, dynamic>{'ok': false, 'errore': 'non-connesso'};
  }
  Object? compleanni;
  try {
    compleanni = jsonDecode(compleanniJson);
  } catch (_errore) {
    return <String, dynamic>{'ok': false, 'errore': 'json'};
  }
  final risposta = await _chiama(
    '/dati',
    metodo: 'PUT',
    intestazioni: <String, String>{'Authorization': 'Bearer $token'},
    corpo: <String, dynamic>{'compleanni': compleanni},
  );
  if (risposta['ok'] != true && risposta['errore'] == 'sessione') {
    await _dimenticaSessione();
  }
  return risposta;
}
