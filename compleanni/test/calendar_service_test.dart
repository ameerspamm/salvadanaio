import 'package:compleanni/services/calendar_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.khalifa.compleanni/calendar');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('legge i calendari ordinando prima quello principale', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'listCalendars') {
        return <Map<String, Object>>[
          <String, Object>{
            'id': '2',
            'name': 'Famiglia',
            'account': 'iCloud',
            'color': 0xFF00AA00,
            'isPrimary': false,
          },
          <String, Object>{
            'id': '1',
            'name': 'Personale',
            'account': 'iCloud',
            'color': 0xFFE85D75,
            'isPrimary': true,
          },
        ];
      }
      return null;
    });

    final service = CalendarService(canale: channel);
    final calendari = await service.calendari();

    expect(calendari, hasLength(2));
    expect(calendari.first.id, '1');
    expect(calendari.first.primario, isTrue);
    expect(calendari.last.etichetta, 'Famiglia · iCloud');
  });

  test('crea un evento e restituisce l\'identificativo testuale', () async {
    MethodCall? chiamata;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'addBirthday') {
        chiamata = call;
        return 'evento-apple-42';
      }
      return null;
    });

    final service = CalendarService(canale: channel);
    final id = await service.aggiungiCompleanno(
      nome: 'Anna',
      giorno: 20,
      mese: 12,
      anno: 1990,
      note: 'Torta',
      promemoriaMinuti: 1440,
      calendarId: 'calendario-1',
    );

    expect(id, 'evento-apple-42');
    expect(chiamata?.arguments['calendarId'], 'calendario-1');
    expect(chiamata?.arguments['reminderMinutes'], 1440);
  });

  test('trasforma gli errori di piattaforma in messaggi leggibili', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'permesso_calendario',
        message: 'Accesso negato',
      );
    });

    final service = CalendarService(canale: channel);

    await expectLater(
      service.haPermesso(),
      throwsA(
        isA<CalendarException>().having(
          (errore) => errore.messaggio,
          'messaggio',
          'Accesso negato',
        ),
      ),
    );
  });
}
