import 'package:flutter/material.dart';

import '../models/compleanno.dart';
import '../services/calendar_service.dart';
import '../services/notification_service.dart';

class BirthdayFormScreen extends StatefulWidget {
  const BirthdayFormScreen({
    super.key,
    required this.calendarService,
    required this.notificationService,
    this.esistente,
  });

  final CalendarService calendarService;
  final NotificationService notificationService;
  final Compleanno? esistente;

  @override
  State<BirthdayFormScreen> createState() => _BirthdayFormScreenState();
}

class _BirthdayFormScreenState extends State<BirthdayFormScreen> {
  static const Map<int, String> _opzioniPromemoria = <int, String>{
    -1: 'Nessun promemoria',
    0: 'Il giorno stesso',
    1440: '1 giorno prima',
    4320: '3 giorni prima',
    10080: '1 settimana prima',
  };

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeController;
  late final TextEditingController _noteController;

  int? _giorno;
  int? _mese;
  int? _anno;
  bool _annoSconosciuto = false;
  bool _erroreData = false;
  bool _calendario = true;
  bool _notificaApp = true;
  int _oraNotifica = 9;
  int _minutoNotifica = 0;
  int _promemoria = 1440;
  String? _calendarId;
  List<CalendarioTelefono> _calendari = <CalendarioTelefono>[];
  bool _caricandoCalendari = false;
  bool _permessoMancante = false;
  String? _erroreCalendario;
  bool _salvataggio = false;

  @override
  void initState() {
    super.initState();
    final esistente = widget.esistente;
    _nomeController = TextEditingController(text: esistente?.nome ?? '');
    _noteController = TextEditingController(text: esistente?.note ?? '');

    if (esistente != null) {
      _giorno = esistente.giorno;
      _mese = esistente.mese;
      _anno = esistente.anno;
      _annoSconosciuto = esistente.anno == null;
      _calendario = esistente.nelCalendario;
      _notificaApp = esistente.notificaApp;
      _oraNotifica = esistente.oraNotifica;
      _minutoNotifica = esistente.minutoNotifica;
      if (_oraNotifica < 0 || _oraNotifica > 23) {
        _oraNotifica = 9;
      }
      if (_minutoNotifica < 0 || _minutoNotifica > 59) {
        _minutoNotifica = 0;
      }
      _promemoria = esistente.promemoriaMinuti;
      _calendarId = esistente.calendarId;
      if (!_opzioniPromemoria.containsKey(_promemoria)) {
        _promemoria = 1440;
      }
    }

    if (esistente == null && widget.notificationService.isWeb) {
      // Sul web le notifiche si attivano con un tocco esplicito.
      _notificaApp = false;
    }

    if (_calendario && !widget.calendarService.isWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _caricaCalendari();
        }
      });
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String get _testoData {
    if (_giorno == null || _mese == null) {
      return 'Scegli giorno e mese';
    }
    final base = '$_giorno ${Compleanno.nomiMesi[_mese! - 1]}';
    if (_annoSconosciuto) {
      return base;
    }
    if (_anno == null) {
      return '$base · anno da scegliere';
    }
    return '$base $_anno';
  }

  Future<void> _scegliData() async {
    final oggi = DateTime.now();
    final dataIniziale = _giorno != null && _mese != null
        ? DateTime(_anno ?? 2000, _mese!, _giorno!)
        : DateTime(2000, oggi.month, oggi.day);

    final scelta = await showDatePicker(
      context: context,
      initialDate: dataIniziale,
      firstDate: DateTime(1900),
      lastDate: DateTime(oggi.year, oggi.month, oggi.day),
      helpText: 'Data di nascita',
      cancelText: 'Annulla',
      confirmText: 'Scegli',
    );

    if (scelta == null || !mounted) {
      return;
    }
    setState(() {
      _giorno = scelta.day;
      _mese = scelta.month;
      _anno = scelta.year;
      _erroreData = false;
    });
  }

  bool get _mostraPromemoria => _calendario || _notificaApp;

  String get _testoOrario {
    final ora = _oraNotifica.toString().padLeft(2, '0');
    final minuto = _minutoNotifica.toString().padLeft(2, '0');
    return '$ora:$minuto';
  }

  Future<void> _scegliOrario() async {
    final scelta = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _oraNotifica, minute: _minutoNotifica),
      helpText: 'Orario della notifica',
      cancelText: 'Annulla',
      confirmText: 'Scegli',
    );
    if (scelta == null || !mounted) {
      return;
    }
    setState(() {
      _oraNotifica = scelta.hour;
      _minutoNotifica = scelta.minute;
    });
  }

  String _messaggioNotificaWeb(String esito) {
    switch (esito) {
      case 'non-installata':
        return 'Per ricevere le notifiche, aggiungi Compleanni alla schermata '
            'Home. In Safari tocca Condividi, poi «Aggiungi alla schermata '
            'Home». Apri Compleanni dall\'icona e riprova.';
      case 'negato':
        return 'Le notifiche sono bloccate. Su iPhone apri Impostazioni → '
            'Compleanni → Notifiche e scegli «Consenti».';
      case 'non-supportato':
        return 'Questo browser non supporta le notifiche. Usa un iPhone con '
            'iOS 16.4 o successivo, con l\'app aggiunta alla schermata Home.';
      default:
        return 'Non è stato possibile attivare le notifiche. Controlla la '
            'connessione e riprova.';
    }
  }

  Future<void> _cambiaNotificaApp(bool valore) async {
    if (!valore) {
      setState(() => _notificaApp = false);
      return;
    }

    setState(() => _notificaApp = true);
    if (widget.notificationService.isWeb) {
      final esito = await widget.notificationService.attivaNotificheWeb();
      if (!mounted) {
        return;
      }
      if (esito != 'ok') {
        setState(() => _notificaApp = false);
        await _mostraErroreNotifica(_messaggioNotificaWeb(esito));
      }
      return;
    }

    var permesso = await widget.notificationService.haPermesso();
    if (!permesso) {
      permesso = await widget.notificationService.richiediPermesso();
    }
    if (!mounted) {
      return;
    }
    if (!permesso) {
      setState(() => _notificaApp = false);
      _mostraMessaggio(
        'Per ricevere la notifica, consenti le notifiche dalle impostazioni '
        'del telefono.',
      );
    }
  }

  Future<void> _cambiaCalendario(bool valore) async {
    if (!valore) {
      setState(() {
        _calendario = false;
        _erroreCalendario = null;
        _permessoMancante = false;
      });
      return;
    }

    setState(() => _calendario = true);
    await _caricaCalendari(chiediPermesso: true);
  }

  Future<void> _caricaCalendari({bool chiediPermesso = false}) async {
    if (!mounted) {
      return;
    }

    setState(() {
      _caricandoCalendari = true;
      _erroreCalendario = null;
      _permessoMancante = false;
    });

    try {
      var permesso = await widget.calendarService.haPermesso();
      if (!permesso && chiediPermesso) {
        permesso = await widget.calendarService.richiediPermesso();
      }

      if (!mounted) {
        return;
      }

      if (!permesso) {
        setState(() {
          _caricandoCalendari = false;
          _permessoMancante = true;
          _erroreCalendario =
              'Serve l\'accesso al calendario per creare il promemoria. '
              'Puoi consentirlo qui o dalle impostazioni del telefono.';
        });
        return;
      }

      final calendari = await widget.calendarService.calendari();
      if (!mounted) {
        return;
      }

      if (calendari.isEmpty) {
        setState(() {
          _caricandoCalendari = false;
          _erroreCalendario =
              'Nessun calendario scrivibile trovato. Aggiungi un account '
              'Google o un calendario locale nelle impostazioni del telefono.';
        });
        return;
      }

      setState(() {
        _calendari = calendari;
        _caricandoCalendari = false;

        final idAttuale = _calendarId;
        if (idAttuale == null ||
            !calendari.any((calendario) => calendario.id == idAttuale)) {
          var scelto = calendari.first;
          for (final calendario in calendari) {
            if (calendario.primario) {
              scelto = calendario;
              break;
            }
          }
          _calendarId = scelto.id;
        }
      });
    } on CalendarException catch (errore) {
      if (!mounted) {
        return;
      }
      setState(() {
        _caricandoCalendari = false;
        _erroreCalendario = errore.messaggio;
      });
    }
  }

  Future<void> _salva() async {
    if (_salvataggio) {
      return;
    }

    FocusScope.of(context).unfocus();
    final formValido = _formKey.currentState?.validate() ?? false;
    if (!formValido) {
      return;
    }

    if (_giorno == null || _mese == null) {
      setState(() => _erroreData = true);
      _mostraMessaggio('Scegli la data del compleanno.');
      return;
    }

    setState(() {
      _salvataggio = true;
      _erroreCalendario = null;
      _permessoMancante = false;
    });

    final notificheWeb = widget.notificationService.isWeb;
    if (notificheWeb && _notificaApp && _promemoria >= 0) {
      final esito = await widget.notificationService.attivaNotificheWeb();
      if (!mounted) {
        return;
      }
      if (esito != 'ok') {
        setState(() => _salvataggio = false);
        await _mostraErroreNotifica(_messaggioNotificaWeb(esito));
        return;
      }
    }
    if (!notificheWeb && _notificaApp && _promemoria >= 0) {
      var permesso = await widget.notificationService.haPermesso();
      if (!permesso) {
        permesso = await widget.notificationService.richiediPermesso();
      }
      if (!mounted) {
        return;
      }
      if (!permesso) {
        setState(() => _salvataggio = false);
        await _mostraErroreNotifica(
          'Accesso alle notifiche non concesso. Puoi consentirlo qui o dalle '
          'impostazioni del telefono.',
        );
        return;
      }
    }

    var record = Compleanno(
      id: widget.esistente?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      nome: _nomeController.text.trim(),
      giorno: _giorno!,
      mese: _mese!,
      anno: _annoSconosciuto ? null : _anno,
      note: _noteController.text.trim(),
      promemoriaMinuti: _promemoria,
      notificaApp: _notificaApp,
      oraNotifica: _oraNotifica,
      minutoNotifica: _minutoNotifica,
      calendarId: widget.esistente?.calendarId,
      eventId: widget.esistente?.eventId,
    );

    try {
      if (_calendario && widget.calendarService.isWeb) {
        final eventoId = await widget.calendarService.aggiungiCompleanno(
          nome: record.nome,
          giorno: record.giorno,
          mese: record.mese,
          anno: record.anno,
          note: record.note,
          promemoriaMinuti: record.promemoriaMinuti,
          calendarId: _calendarId ?? 'ics',
          uid: record.id,
        );
        record = record.conEvento('ics', eventoId);
      } else if (_calendario) {
        var permesso = await widget.calendarService.haPermesso();
        if (!permesso) {
          permesso = await widget.calendarService.richiediPermesso();
        }
        if (!permesso) {
          throw const CalendarException(
            'Accesso al calendario non concesso. Per salvare solo '
            'nell\'app, disattiva «Aggiungi al calendario».',
          );
        }

        final calendari = await widget.calendarService.calendari();
        if (calendari.isEmpty) {
          throw const CalendarException(
            'Nessun calendario scrivibile trovato sul telefono.',
          );
        }

        var idCalendario = _calendarId;
        if (idCalendario == null ||
            !calendari.any((calendario) => calendario.id == idCalendario)) {
          idCalendario = calendari.first.id;
          for (final calendario in calendari) {
            if (calendario.primario) {
              idCalendario = calendario.id;
              break;
            }
          }
        }
        final idCalendarioScelto = idCalendario;
        if (idCalendarioScelto == null) {
          throw const CalendarException(
            'Nessun calendario scrivibile selezionato.',
          );
        }

        final eventoId = await widget.calendarService.aggiungiCompleanno(
          nome: record.nome,
          giorno: record.giorno,
          mese: record.mese,
          anno: record.anno,
          note: record.note,
          promemoriaMinuti: record.promemoriaMinuti,
          calendarId: idCalendarioScelto,
        );

        final vecchioEvento = widget.esistente?.eventId;
        if (vecchioEvento != null) {
          try {
            await widget.calendarService.eliminaEvento(vecchioEvento);
          } catch (_) {
            // Se non riesco a togliere il vecchio evento, annullo quello
            // nuovo per non lasciare due promemoria nel calendario.
            try {
              await widget.calendarService.eliminaEvento(eventoId);
            } catch (_) {
              // Ignorato: l'errore originale è più utile all'utente.
            }
            rethrow;
          }
        }

        record = record.conEvento(idCalendarioScelto, eventoId);
      } else {
        final vecchioEvento = widget.esistente?.eventId;
        if (vecchioEvento != null) {
          await widget.calendarService.eliminaEvento(vecchioEvento);
        }
        record = record.senzaEvento();
      }

      if (!notificheWeb) {
        await widget.notificationService.programma(record);
      }

      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(record);
    } on CalendarException catch (errore) {
      if (!mounted) {
        return;
      }
      setState(() {
        _salvataggio = false;
        _erroreCalendario = errore.messaggio;
      });
      await _mostraErroreCalendario(errore.messaggio);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _salvataggio = false);
      await _mostraErroreCalendario(
        'Si è verificato un errore imprevisto durante il salvataggio.',
      );
    }
  }

  Future<void> _mostraErroreNotifica(String messaggio) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.notifications_off_outlined),
        title: const Text('Notifica non attivata'),
        content: Text(
          '$messaggio\n\n'
          'Puoi riprovare. Se vuoi salvare il compleanno senza notifica '
          'dell\'app, disattiva «Notifica dall\'app».',
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Ho capito'),
          ),
        ],
      ),
    );
  }

  Future<void> _mostraErroreCalendario(String messaggio) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.event_busy),
        title: Text(
          widget.calendarService.isWeb
              ? 'File non scaricato'
              : 'Calendario non aggiornato',
        ),
        content: Text(
          widget.calendarService.isWeb
              ? '$messaggio\n\nRiprova: il file .ics verrà scaricato di nuovo.'
              : '$messaggio\n\n'
                  'Puoi riprovare. Se vuoi salvare il compleanno solo '
                  'nell\'app, disattiva «Aggiungi al calendario».',
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Ho capito'),
          ),
        ],
      ),
    );
  }

  void _mostraMessaggio(String messaggio) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(messaggio)));
  }

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final modificando = widget.esistente != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(modificando ? 'Modifica compleanno' : 'Nuovo compleanno'),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: FilledButton.icon(
          onPressed: _salvataggio ? null : _salva,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          icon: _salvataggio
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : const Icon(Icons.check_rounded),
          label: Text(_salvataggio ? 'Salvataggio...' : 'Salva compleanno'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    schema.primaryContainer,
                    schema.tertiaryContainer,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: schema.surface.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.cake_outlined,
                      size: 30,
                      color: schema.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      modificando
                          ? 'Aggiorna la data e il promemoria annuale.'
                          : 'Inserisci la data una sola volta: al resto penserà il calendario.',
                      style: TextStyle(
                        color: schema.onPrimaryContainer,
                        fontSize: 13.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            _TitoloSezione(testo: 'Chi festeggia?'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nomeController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Nome e cognome',
                hintText: 'Es. Anna Rossi',
                prefixIcon: Icon(Icons.person_outline),
                counterText: '',
              ),
              validator: (valore) {
                if (valore == null || valore.trim().isEmpty) {
                  return 'Scrivi il nome della persona.';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            _TitoloSezione(testo: 'Data del compleanno'),
            const SizedBox(height: 10),
            Material(
              color: schema.surface,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _scegliData,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _erroreData ? schema.error : schema.outlineVariant,
                      width: _erroreData ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.calendar_month_outlined,
                        color: _erroreData ? schema.error : schema.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Giorno e mese',
                              style: TextStyle(
                                color: schema.onSurfaceVariant,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _testoData,
                              style: TextStyle(
                                color: _giorno == null
                                    ? schema.onSurfaceVariant
                                    : schema.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: schema.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              value: _annoSconosciuto,
              onChanged: (valore) {
                setState(() {
                  _annoSconosciuto = valore;
                  if (!valore && _anno == null && _giorno != null) {
                    _anno = 2000;
                  }
                });
              },
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Non conosco l\'anno di nascita',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Verranno salvati solo giorno e mese.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 20),
            _TitoloSezione(testo: 'Calendario e promemoria'),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              value: _calendario,
              onChanged: _salvataggio ? null : _cambiaCalendario,
              contentPadding: EdgeInsets.zero,
              secondary: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: schema.primaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.event_repeat,
                  color: schema.onPrimaryContainer,
                  size: 21,
                ),
              ),
              title: const Text(
                'Aggiungi al calendario',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                widget.calendarService.isWeb
                    ? 'Scarica un evento .ics da aggiungere al Calendario.'
                    : 'Crea un evento che si ripete ogni anno.',
                style: const TextStyle(fontSize: 12.2),
              ),
            ),
            if (_calendario) ...<Widget>[
              const SizedBox(height: 10),
              _costruisciSezioneCalendario(context),
            ] else
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: schema.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.info_outline,
                      size: 19,
                      color: schema.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Il compleanno resterà solo nell\'app e non verrà '
                        'aggiunto al calendario.',
                        style: TextStyle(
                          color: schema.onSurfaceVariant,
                          fontSize: 12.3,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            SwitchListTile.adaptive(
              value: _notificaApp,
              onChanged: _salvataggio ? null : _cambiaNotificaApp,
              contentPadding: EdgeInsets.zero,
              secondary: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: schema.tertiaryContainer,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: schema.onTertiaryContainer,
                  size: 21,
                ),
              ),
              title: const Text(
                'Notifica dall\'app',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                widget.notificationService.isWeb
                    ? 'Ricevi un avviso sul telefono all\'orario che scegli. '
                        'Serve l\'app aggiunta alla schermata Home.'
                    : 'Ricevi un avviso dall\'app all\'orario che scegli, anche '
                        'senza calendario.',
                style: const TextStyle(fontSize: 12.2),
              ),
            ),
            if (_mostraPromemoria) ...<Widget>[
              const SizedBox(height: 10),
              _costruisciSezionePromemoria(context),
            ],
            const SizedBox(height: 24),
            _TitoloSezione(testo: 'Note facoltative'),
            const SizedBox(height: 10),
            TextField(
              controller: _noteController,
              minLines: 2,
              maxLines: 4,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Es. ama la torta al cioccolato…',
                prefixIcon: Padding(
                  padding: EdgeInsets.only(bottom: 38),
                  child: Icon(Icons.notes_outlined),
                ),
                counterText: '',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _costruisciSezioneCalendario(BuildContext context) {
    final schema = Theme.of(context).colorScheme;

    if (widget.calendarService.isWeb) {
      return _sezioneWeb(context);
    }

    if (_caricandoCalendari) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: schema.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: schema.outlineVariant),
        ),
        child: const Row(
          children: <Widget>[
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            SizedBox(width: 12),
            Text('Ricerca dei calendari…'),
          ],
        ),
      );
    }

    if (_erroreCalendario != null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: schema.errorContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.error_outline,
                  color: schema.onErrorContainer,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _erroreCalendario!,
                    style: TextStyle(
                      color: schema.onErrorContainer,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_permessoMancante)
              FilledButton.tonalIcon(
                onPressed: () => _caricaCalendari(chiediPermesso: true),
                icon: const Icon(Icons.lock_open, size: 18),
                label: const Text('Consenti accesso'),
              )
            else
              TextButton.icon(
                onPressed: () => _caricaCalendari(chiediPermesso: true),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Riprova'),
              ),
          ],
        ),
      );
    }

    if (_calendari.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: <Widget>[
        _CampoDropdown<String>(
          etichetta: 'Calendario',
          icona: Icons.calendar_today_outlined,
          valore: _calendarId,
          elementi: _calendari
              .map(
                (calendario) => DropdownMenuItem<String>(
                  value: calendario.id,
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: Color(calendario.colore),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          calendario.etichetta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: (valore) => setState(() => _calendarId = valore),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              Icons.auto_awesome,
              size: 17,
              color: schema.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'L\'evento si ripeterà ogni anno nello stesso giorno. '
                'Non dovrai più crearne uno nuovo.',
                style: TextStyle(
                  color: schema.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _costruisciSezionePromemoria(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _CampoDropdown<int>(
          etichetta: 'Promemoria',
          icona: Icons.notifications_none,
          valore: _promemoria,
          elementi: _opzioniPromemoria.entries
              .map(
                (opzione) => DropdownMenuItem<int>(
                  value: opzione.key,
                  child: Text(opzione.value),
                ),
              )
              .toList(),
          onChanged: (valore) {
            if (valore != null) {
              setState(() => _promemoria = valore);
            }
          },
        ),
        if (!widget.notificationService.isWeb || _notificaApp) ...<Widget>[
          const SizedBox(height: 12),
          Material(
            color: schema.surface,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _salvataggio ? null : _scegliOrario,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Orario della notifica',
                  prefixIcon: Icon(Icons.schedule),
                ),
                child: Text(
                  _testoOrario,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                Icons.info_outline,
                size: 17,
                color: schema.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'La notifica dell\'app arriva alle $_testoOrario del giorno '
                  'scelto dal promemoria. Esempio: con «1 giorno prima» e '
                  'orario 22:34 arriva alle 22:34 del giorno prima. '
                  'Se scegli «Nessun promemoria» non ricevi notifiche.',
                  style: TextStyle(
                    color: schema.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _sezioneWeb(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: schema.tertiaryContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                Icons.download_outlined,
                size: 20,
                color: schema.onTertiaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Al salvataggio scaricherai un file .ics: aprilo per '
                  'aggiungere l\'evento al Calendario di iPhone. '
                  'Il promemoria si ripeterà ogni anno.',
                  style: TextStyle(
                    color: schema.onTertiaryContainer,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TitoloSezione extends StatelessWidget {
  const _TitoloSezione({required this.testo});

  final String testo;

  @override
  Widget build(BuildContext context) {
    return Text(
      testo,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.1,
          ),
    );
  }
}

class _CampoDropdown<T> extends StatelessWidget {
  const _CampoDropdown({
    required this.etichetta,
    required this.icona,
    required this.valore,
    required this.elementi,
    required this.onChanged,
  });

  final String etichetta;
  final IconData icona;
  final T? valore;
  final List<DropdownMenuItem<T>> elementi;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: etichetta,
        prefixIcon: Icon(icona),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: valore,
          isExpanded: true,
          isDense: true,
          borderRadius: BorderRadius.circular(18),
          items: elementi,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
