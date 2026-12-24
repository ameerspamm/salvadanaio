import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Calcola il verifier PBKDF2-HMAC-SHA256 in base64url senza padding.
///
/// È lo stesso valore che calcola il browser con Web Crypto (auth.js).
String derivaVerifierPbkdf2(String password, String saleB64u, int iterazioni) {
  final byte = pbkdf2Sha256(
    utf8.encode(password),
    daB64u(saleB64u),
    iterazioni,
    32,
  );
  return aB64u(byte);
}

/// PBKDF2 con HMAC-SHA256 (RFC 2898).
Uint8List pbkdf2Sha256(
  List<int> password,
  List<int> sale,
  int iterazioni,
  int lunghezza,
) {
  final hmac = Hmac(sha256, password);
  final blocchi = (lunghezza + 31) ~/ 32;
  final risultato = BytesBuilder(copy: false);
  for (var blocco = 1; blocco <= blocchi; blocco++) {
    final input = <int>[
      ...sale,
      (blocco >> 24) & 0xff,
      (blocco >> 16) & 0xff,
      (blocco >> 8) & 0xff,
      blocco & 0xff,
    ];
    var u = hmac.convert(input).bytes;
    final t = Uint8List.fromList(u);
    for (var i = 1; i < iterazioni; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
   risultato.add(t);
  }
  return Uint8List.fromList(risultato.toBytes().sublist(0, lunghezza));
}

String aB64u(List<int> bytes) {
  return base64Url.encode(bytes).replaceAll('=', '');
}

Uint8List daB64u(String testo) {
  var pulito = testo.replaceAll('-', '+').replaceAll('_', '/');
  while (pulito.length % 4 != 0) {
    pulito += '=';
  }
  return Uint8List.fromList(base64.decode(pulito));
}
