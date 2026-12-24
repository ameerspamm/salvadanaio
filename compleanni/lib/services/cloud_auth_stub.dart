// Versione usata fuori dal web (Android, iOS, test): nessun account cloud.

Future<Map<String, dynamic>> authStato() async =>
    <String, dynamic>{'connesso': false};

Future<Map<String, dynamic>> authAccediGoogle() async =>
    <String, dynamic>{'ok': false, 'errore': 'non-supportato'};

Future<Map<String, dynamic>> authRegistra(String email, String password) async =>
    <String, dynamic>{'ok': false, 'errore': 'non-supportato'};

Future<Map<String, dynamic>> authAccediEmail(
  String email,
  String password,
) async =>
    <String, dynamic>{'ok': false, 'errore': 'non-supportato'};

Future<Map<String, dynamic>> authEsci() async => <String, dynamic>{'ok': true};

Future<Map<String, dynamic>> authScarica() async =>
    <String, dynamic>{'ok': false, 'errore': 'non-supportato'};

Future<Map<String, dynamic>> authSalva(String compleanniJson) async =>
    <String, dynamic>{'ok': false, 'errore': 'non-supportato'};
