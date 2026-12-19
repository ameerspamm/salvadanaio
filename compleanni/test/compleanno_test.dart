import 'package:compleanni/models/compleanno.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Compleanno', () {
    const anna = Compleanno(
      id: '1',
      nome: 'Anna',
      giorno: 20,
      mese: 12,
      anno: 1990,
    );

    test('calcola il prossimo compleanno nello stesso anno', () {
      final adesso = DateTime(2026, 12, 12);
      expect(anna.prossimoCompleanno(adesso), DateTime(2026, 12, 20));
      expect(anna.giorniAlProssimo(adesso), 8);
      expect(anna.etaCheCompie(adesso), 36);
      expect(anna.eOggi(adesso), isFalse);
    });

    test('se la data è passata usa l\'anno successivo', () {
      final adesso = DateTime(2026, 12, 21);
      expect(anna.prossimoCompleanno(adesso), DateTime(2027, 12, 20));
      expect(anna.etaCheCompie(adesso), 37);
    });

    test('riconosce il compleanno di oggi', () {
      final adesso = DateTime(2026, 12, 20, 15, 30);
      expect(anna.giorniAlProssimo(adesso), 0);
      expect(anna.eOggi(adesso), isTrue);
    });

    test('gestisce il 29 febbraio negli anni non bisestili', () {
      const bisestile = Compleanno(
        id: '2',
        nome: 'Lea',
        giorno: 29,
        mese: 2,
        anno: 2000,
      );

      expect(
        bisestile.prossimoCompleanno(DateTime(2026, 1, 10)),
        DateTime(2026, 2, 28),
      );
      expect(
        bisestile.prossimoCompleanno(DateTime(2027, 3, 1)),
        DateTime(2028, 2, 29),
      );
      expect(bisestile.etaCheCompie(DateTime(2027, 3, 1)), 28);
    });

    test('formatta la data e le iniziali', () {
      expect(anna.dataEstesa, '20 dicembre 1990');
      expect(anna.dataCorta, '20 dic');
      expect(anna.meseBreve, 'DIC');
      expect(anna.iniziale, 'A');
      expect(anna.nelCalendario, isFalse);
    });

    test('sopravvive al salvataggio JSON', () {
      final conEvento = anna.conEvento('calendario-1', 'evento-42');
      final letto = Compleanno.fromJson(conEvento.toJson());

      expect(letto.id, anna.id);
      expect(letto.nome, anna.nome);
      expect(letto.giorno, anna.giorno);
      expect(letto.mese, anna.mese);
      expect(letto.anno, anna.anno);
      expect(letto.calendarId, 'calendario-1');
      expect(letto.eventId, 'evento-42');
      expect(letto.nelCalendario, isTrue);
    });

    test('accetta anche vecchi identificativi numerici', () {
      final letto = Compleanno.fromJson(<String, dynamic>{
        'id': '3',
        'nome': 'Marco',
        'giorno': 1,
        'mese': 1,
        'eventId': 77,
      });

      expect(letto.eventId, '77');
    });
  });
}
