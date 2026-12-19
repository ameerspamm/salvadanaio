/// Un compleanno salvato nell'app.
///
/// [anno] è facoltativo: si può ricordare solo giorno e mese. Quando è
/// presente, l'app può anche calcolare quanti anni compie la persona.
class Compleanno {
  const Compleanno({
    required this.id,
    required this.nome,
    required this.giorno,
    required this.mese,
    this.anno,
    this.note = '',
    this.promemoriaMinuti = 1440,
    this.notificaApp = true,
    this.oraNotifica = 9,
    this.minutoNotifica = 0,
    this.calendarId,
    this.eventId,
  });

  final String id;
  final String nome;
  final int giorno;
  final int mese;
  final int? anno;
  final String note;

  /// Minuti prima dell'evento per il promemoria del calendario.
  /// -1 significa nessun promemoria.
  final int promemoriaMinuti;

  /// Vero se l'app deve inviare anche la sua notifica annuale.
  final bool notificaApp;

  /// Ora (0-23) e minuto (0-59) in cui arriva la notifica dell'app.
  final int oraNotifica;
  final int minutoNotifica;

  /// Identificativo del calendario scelto (Android o Apple).
  final String? calendarId;

  /// Identificativo dell'evento creato nel calendario del telefono.
  final String? eventId;

  static const List<String> nomiMesi = <String>[
    'gennaio',
    'febbraio',
    'marzo',
    'aprile',
    'maggio',
    'giugno',
    'luglio',
    'agosto',
    'settembre',
    'ottobre',
    'novembre',
    'dicembre',
  ];

  static const List<String> mesiBrevi = <String>[
    'GEN',
    'FEB',
    'MAR',
    'APR',
    'MAG',
    'GIU',
    'LUG',
    'AGO',
    'SET',
    'OTT',
    'NOV',
    'DIC',
  ];

  bool get nelCalendario => eventId != null;

  String get iniziale {
    final pulito = nome.trim();
    if (pulito.isEmpty) {
      return '?';
    }
    return pulito.substring(0, 1).toUpperCase();
  }

  String get meseBreve => mesiBrevi[mese - 1];

  String get nomeMese => nomiMesi[mese - 1];

  String get dataEstesa {
    final base = '$giorno $nomeMese';
    return anno == null ? base : '$base $anno';
  }

  String get dataCorta => '$giorno ${meseBreve.toLowerCase()}';

  /// Data del prossimo compleanno, con il 29 febbraio spostato al 28
  /// negli anni non bisestili.
  DateTime prossimoCompleanno(DateTime adesso) {
    final oggi = DateTime(adesso.year, adesso.month, adesso.day);
    var data = _dataPerAnno(oggi.year);
    if (data.isBefore(oggi)) {
      data = _dataPerAnno(oggi.year + 1);
    }
    return data;
  }

  int giorniAlProssimo(DateTime adesso) {
    final oggi = DateTime(adesso.year, adesso.month, adesso.day);
    return prossimoCompleanno(adesso).difference(oggi).inDays;
  }

  bool eOggi(DateTime adesso) => giorniAlProssimo(adesso) == 0;

  /// Età che la persona compie al prossimo compleanno.
  int? etaCheCompie(DateTime adesso) {
    if (anno == null) {
      return null;
    }
    return prossimoCompleanno(adesso).year - anno!;
  }

  DateTime _dataPerAnno(int annoScelto) {
    // Il giorno 0 del mese successivo è l'ultimo giorno del mese richiesto.
    final ultimoGiorno = DateTime(annoScelto, mese + 1, 0).day;
    final giornoSicuro = giorno > ultimoGiorno ? ultimoGiorno : giorno;
    return DateTime(annoScelto, mese, giornoSicuro);
  }

  Compleanno conEvento(String nuovoCalendarId, String nuovoEventId) {
    return Compleanno(
      id: id,
      nome: nome,
      giorno: giorno,
      mese: mese,
      anno: anno,
      note: note,
      promemoriaMinuti: promemoriaMinuti,
      notificaApp: notificaApp,
      oraNotifica: oraNotifica,
      minutoNotifica: minutoNotifica,
      calendarId: nuovoCalendarId,
      eventId: nuovoEventId,
    );
  }

  Compleanno senzaEvento() {
    return Compleanno(
      id: id,
      nome: nome,
      giorno: giorno,
      mese: mese,
      anno: anno,
      note: note,
      promemoriaMinuti: promemoriaMinuti,
      notificaApp: notificaApp,
      oraNotifica: oraNotifica,
      minutoNotifica: minutoNotifica,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nome': nome,
      'giorno': giorno,
      'mese': mese,
      'anno': anno,
      'note': note,
      'promemoriaMinuti': promemoriaMinuti,
      'notificaApp': notificaApp,
      'oraNotifica': oraNotifica,
      'minutoNotifica': minutoNotifica,
      'calendarId': calendarId,
      'eventId': eventId,
    };
  }

  factory Compleanno.fromJson(Map<String, dynamic> json) {
    return Compleanno(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      nome: json['nome'] as String? ?? '',
      giorno: (json['giorno'] as num?)?.toInt() ?? 1,
      mese: (json['mese'] as num?)?.toInt() ?? 1,
      anno: (json['anno'] as num?)?.toInt(),
      note: json['note'] as String? ?? '',
      promemoriaMinuti: (json['promemoriaMinuti'] as num?)?.toInt() ?? 1440,
      notificaApp: json['notificaApp'] as bool? ?? true,
      oraNotifica: (json['oraNotifica'] as num?)?.toInt() ?? 9,
      minutoNotifica: (json['minutoNotifica'] as num?)?.toInt() ?? 0,
      calendarId: json['calendarId'] as String?,
      eventId: json['eventId']?.toString(),
    );
  }
}
