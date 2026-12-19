import 'dart:convert';

/// Costruisce il contenuto di un file iCalendar (`.ics`) con un evento
/// "tutto il giorno" che si ripete ogni anno.
///
/// Viene usato dalla versione web: il browser scarica il file e l'utente lo
/// apre nel Calendario di iPhone (o in Google Calendar). La ricorrenza e il
/// promemoria sono gli stessi creati su Android e iOS.
String costruisciIcs({
  required String nome,
  required int giorno,
  required int mese,
  required int? anno,
  required String note,
  required int promemoriaMinuti,
  String? uid,
  DateTime? adesso,
}) {
  final oggi = _soloData(adesso ?? DateTime.now());
  var annoEvento = oggi.year;
  var inizio = _dataSicura(annoEvento, mese, giorno);
  if (inizio.isBefore(oggi)) {
    annoEvento += 1;
    inizio = _dataSicura(annoEvento, mese, giorno);
  }
  final fine = inizio.add(const Duration(days: 1));

  final titolo = 'Compleanno di $nome';
  final descrizione = _descrizione(nome, anno, annoEvento, note);

  // Per il 29 febbraio si usa l'ultimo giorno di febbraio, così l'evento
  // esiste anche negli anni non bisestili.
  final regola = (mese == 2 && giorno == 29)
      ? 'FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=-1'
      : 'FREQ=YEARLY';

  final righe = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Compleanni//Calendario//IT',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'BEGIN:VEVENT',
    'UID:${_uid(nome, giorno, mese, anno, uid)}',
    'DTSTAMP:${_dataOraUtc(DateTime.now().toUtc())}',
    'DTSTART;VALUE=DATE:${_dataIcs(inizio)}',
    'DTEND;VALUE=DATE:${_dataIcs(fine)}',
    'SUMMARY:${_testo(titolo)}',
    'DESCRIPTION:${_testo(descrizione)}',
    'STATUS:CONFIRMED',
    'TRANSP:TRANSPARENT',
    'RRULE:$regola',
  ];

  if (promemoriaMinuti >= 0) {
    righe.addAll(<String>[
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'DESCRIPTION:${_testo(titolo)}',
      'TRIGGER:${_trigger(promemoriaMinuti)}',
      'END:VALARM',
    ]);
  }

  righe.addAll(<String>['END:VEVENT', 'END:VCALENDAR']);

  return '${righe.map(_piega).join('\r\n')}\r\n';
}

/// Nome del file da proporre al browser, ricavato dal nome della persona.
String nomeFileIcs(String nome) {
  final slug = nome
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'compleanno.ics' : 'compleanno-$slug.ics';
}

String _descrizione(String nome, int? annoNascita, int annoEvento, String note) {
  final buffer = StringBuffer('Compleanno di $nome');
  if (annoNascita != null && annoNascita > 0) {
    buffer.write('\nAnno di nascita: $annoNascita');
    buffer.write('\nCompie ${annoEvento - annoNascita} anni nel $annoEvento');
  }
  if (note.isNotEmpty) {
    buffer.write('\n\n$note');
  }
  buffer.write('\n\nEvento ricorrente ogni anno creato con Compleanni.');
  return buffer.toString();
}

String _uid(String nome, int giorno, int mese, int? anno, String? uid) {
  final esplicito = uid?.trim();
  if (esplicito != null && esplicito.isNotEmpty) {
    final pulito = esplicito.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
    return 'compleanno-$pulito@compleanni.app';
  }
  final data =
      '${giorno.toString().padLeft(2, '0')}${mese.toString().padLeft(2, '0')}${anno ?? 0}';
  final slug = nome
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return 'compleanno-$slug-$data@compleanni.app';
}

String _trigger(int minuti) {
  if (minuti <= 0) {
    return 'PT0S';
  }
  if (minuti % 1440 == 0) {
    return '-P${minuti ~/ 1440}D';
  }
  return '-PT${minuti}M';
}

String _testo(String valore) {
  return valore
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\r\n', '\\n')
      .replaceAll('\n', '\\n')
      .replaceAll('\r', '\\n');
}

/// Manda a capo le righe oltre i 75 ottetti come richiede lo standard
/// iCalendar, senza spezzare i caratteri accentati.
String _piega(String riga) {
  const limite = 74;
  if (utf8.encode(riga).length <= limite) {
    return riga;
  }

  final risultato = StringBuffer();
  var corrente = StringBuffer();
  var lunghezza = 0;

  for (final rune in riga.runes) {
    final carattere = String.fromCharCode(rune);
    final peso = utf8.encode(carattere).length;
    if (lunghezza + peso > limite && lunghezza > 0) {
      risultato.write(corrente);
      risultato.write('\r\n ');
      corrente = StringBuffer();
      lunghezza = 0;
    }
    corrente.write(carattere);
    lunghezza += peso;
  }
  risultato.write(corrente);
  return risultato.toString();
}

DateTime _soloData(DateTime data) =>
    DateTime(data.year, data.month, data.day);

DateTime _dataSicura(int annoScelto, int mese, int giorno) {
  final ultimoGiorno = DateTime(annoScelto, mese + 1, 0).day;
  return DateTime(
    annoScelto,
    mese,
    giorno > ultimoGiorno ? ultimoGiorno : giorno,
  );
}

String _dataIcs(DateTime data) {
  final anno = data.year.toString().padLeft(4, '0');
  final mese = data.month.toString().padLeft(2, '0');
  final giorno = data.day.toString().padLeft(2, '0');
  return '$anno$mese$giorno';
}

String _dataOraUtc(DateTime data) {
  final ora = data.hour.toString().padLeft(2, '0');
  final minuti = data.minute.toString().padLeft(2, '0');
  final secondi = data.second.toString().padLeft(2, '0');
  return '${_dataIcs(data)}T$ora$minuti${secondi}Z';
}
