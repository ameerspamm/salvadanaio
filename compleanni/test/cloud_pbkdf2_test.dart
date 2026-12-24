import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:compleanni/services/pbkdf2.dart';

Uint8List _daEsadecimale(String testo) {
  final byte = <int>[];
  for (var i = 0; i < testo.length; i += 2) {
    byte.add(int.parse(testo.substring(i, i + 2), radix: 16));
  }
  return Uint8List.fromList(byte);
}

void main() {
  test('PBKDF2-HMAC-SHA256 segue i vettori di prova RFC', () {
    final casi = <Map<String, Object>>[
      <String, Object>{
        'iterazioni': 2,
        'atteso':
            'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      },
      <String, Object>{
        'iterazioni': 4096,
        'atteso':
            'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
      },
    ];
    for (final caso in casi) {
      final risultato = pbkdf2Sha256(
        utf8.encode('password'),
        utf8.encode('salt'),
        caso['iterazioni'] as int,
        32,
      );
      expect(
        risultato,
        _daEsadecimale(caso['atteso'] as String),
        reason: 'iterazioni ${caso['iterazioni']}',
      );
    }
  });

  test('derivaVerifierPbkdf2 usa base64url senza padding', () {
    final sale = aB64u(utf8.encode('salt'));
    final verifier = derivaVerifierPbkdf2('password', sale, 2);
    expect(
      verifier,
      aB64u(
        _daEsadecimale(
          'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
        ),
      ),
    );
    expect(verifier.contains('='), isFalse);
    expect(verifier.contains('+'), isFalse);
    expect(verifier.contains('/'), isFalse);
  });
}
