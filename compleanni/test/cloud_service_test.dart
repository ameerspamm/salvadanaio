import 'package:compleanni/models/compleanno.dart';
import 'package:compleanni/services/cloud_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unisce locale e cloud e mantiene i dati del calendario locali', () {
    const locale = Compleanno(
      id: 'anna',
      nome: 'Anna',
      giorno: 1,
      mese: 1,
      calendarId: 'calendario-1',
      eventId: 'evento-1',
    );
    const cloud = Compleanno(
      id: 'anna',
      nome: 'Anna',
      giorno: 2,
      mese: 1,
      note: 'nota dal cloud',
    );
    const soloCloud = Compleanno(id: 'bruno', nome: 'Bruno', giorno: 3, mese: 2);
    const soloLocale =
        Compleanno(id: 'carla', nome: 'Carla', giorno: 4, mese: 3);

    final uniti = CloudService.unisci(
      <Compleanno>[locale, soloLocale],
      <Compleanno>[cloud, soloCloud],
    );

    expect(uniti, hasLength(3));
    final anna = uniti.firstWhere((compleanno) => compleanno.id == 'anna');
    expect(anna.giorno, 2);
    expect(anna.note, 'nota dal cloud');
    expect(anna.calendarId, 'calendario-1');
    expect(anna.eventId, 'evento-1');
    expect(uniti.any((compleanno) => compleanno.id == 'carla'), isTrue);
    expect(uniti.any((compleanno) => compleanno.id == 'bruno'), isTrue);
  });
}
