import 'package:compleanni/services/ics_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('crea un evento annuale tutto il giorno con promemoria', () {
    final ics = costruisciIcs(
      nome: 'Anna',
      giorno: 20,
      mese: 12,
      anno: 1990,
      note: 'Torta',
      promemoriaMinuti: 1440,
      uid: 'abc-123',
      adesso: DateTime(2026, 12, 19),
    );

    final srotolato = ics.replaceAll('\r\n ', '');

    expect(ics, contains('BEGIN:VCALENDAR'));
    expect(ics, contains('BEGIN:VEVENT'));
    expect(ics, contains('DTSTART;VALUE=DATE:20261220'));
    expect(ics, contains('DTEND;VALUE=DATE:20261221'));
    expect(ics, contains('RRULE:FREQ=YEARLY'));
    expect(ics, contains('TRIGGER:-P1D'));
    expect(ics, contains('UID:compleanno-abc-123@compleanni.app'));
    expect(srotolato, contains('SUMMARY:Compleanno di Anna'));
    expect(srotolato, contains('Compie 36 anni nel 2026'));
    expect(ics, endsWith('\r\n'));
  });

  test('il 29 febbraio usa l\'ultimo giorno di febbraio', () {
    final ics = costruisciIcs(
      nome: 'Lea',
      giorno: 29,
      mese: 2,
      anno: null,
      note: '',
      promemoriaMinuti: -1,
      adesso: DateTime(2027, 1, 10),
    );

    expect(ics, contains('DTSTART;VALUE=DATE:20270228'));
    expect(ics, contains('RRULE:FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=-1'));
    expect(ics, isNot(contains('BEGIN:VALARM')));
  });

  test('manda a capo le righe oltre i 75 ottetti', () {
    final nota = List<String>.filled(30, 'festa').join(' ');
    final ics = costruisciIcs(
      nome: 'Anna',
      giorno: 1,
      mese: 1,
      anno: null,
      note: nota,
      promemoriaMinuti: 0,
      adesso: DateTime(2026, 1, 1),
    );

    expect(ics, contains('\r\n '));
    for (final riga in ics.split('\r\n')) {
      expect(riga.length, lessThanOrEqualTo(75));
    }
  });
}
