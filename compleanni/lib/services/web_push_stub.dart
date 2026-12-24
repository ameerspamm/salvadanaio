import '../models/compleanno.dart';

/// Versione usata fuori dal web (Android, iOS, test): le notifiche push del
/// browser non esistono.

bool webPushSupportato() => false;

Future<String> webPushStato() async => 'non-supportato';

Future<String> webPushAttiva() async => 'non-supportato';

Future<String> webPushSincronizza(List<Compleanno> compleanni) async =>
    'non-supportato';

Future<String> webPushDisattiva() async => 'non-supportato';
