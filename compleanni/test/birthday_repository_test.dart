import 'dart:convert';

import 'package:compleanni/models/compleanno.dart';
import 'package:compleanni/services/birthday_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('salva e ricarica i compleanni', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferenze = await SharedPreferences.getInstance();
    final repository = BirthdayRepository(preferenze);

    expect(repository.carica(), isEmpty);

    const compleanno = Compleanno(
      id: 'anna',
      nome: 'Anna',
      giorno: 20,
      mese: 12,
      anno: 1990,
      note: 'Torta al cioccolato',
      eventId: 'evento-1',
      calendarId: 'calendario-1',
    );

    await repository.salva(<Compleanno>[compleanno]);
    final letti = repository.carica();

    expect(letti, hasLength(1));
    expect(letti.first.nome, 'Anna');
    expect(letti.first.note, 'Torta al cioccolato');
    expect(letti.first.eventId, 'evento-1');
  });

  test('ignora dati locali corrotti', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'compleanni.v1': '{non-json',
    });
    final preferenze = await SharedPreferences.getInstance();
    final repository = BirthdayRepository(preferenze);

    expect(repository.carica(), isEmpty);
  });

  test('legge i dati salvati in formato JSON', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'compleanni.v1': jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'luca',
          'nome': 'Luca',
          'giorno': 3,
          'mese': 5,
          'anno': 1988,
        },
      ]),
    });
    final preferenze = await SharedPreferences.getInstance();
    final repository = BirthdayRepository(preferenze);

    final letti = repository.carica();
    expect(letti.single.nome, 'Luca');
    expect(letti.single.dataEstesa, '3 maggio 1988');
  });
}
