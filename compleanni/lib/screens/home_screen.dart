import 'package:flutter/material.dart';

import '../models/compleanno.dart';
import '../services/birthday_repository.dart';
import '../services/calendar_service.dart';
import '../services/cloud_service.dart';
import '../services/notification_service.dart';
import '../services/privacy_link_stub.dart'
    if (dart.library.js_interop) '../services/privacy_link_web.dart' as privacy;
import '../widgets/birthday_card.dart';
import '../widgets/cloud_account_card.dart';
import 'birthday_form_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.calendarService,
    required this.notificationService,
  });

  final BirthdayRepository repository;
  final CalendarService calendarService;
  final NotificationService notificationService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<Compleanno> _compleanni = <Compleanno>[];
  bool _caricamento = true;
  final CloudService _cloud = CloudService();
  CloudUtente? _utente;
  bool _cloudOccupato = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _avvia();
  }

  Future<void> _avvia() async {
    await _carica(mostraCaricamento: true);
    await _inizializzaCloud();
  }

  Future<void> _inizializzaCloud() async {
    if (!_cloud.supportato) {
      return;
    }
    final stato = await _cloud.stato();
    if (!mounted) {
      return;
    }
    if (stato.connesso && stato.email != null) {
      setState(
        () => _utente = CloudUtente(
          email: stato.email!,
          fornitore: stato.fornitore ?? 'email',
        ),
      );
      final errore = await _scaricaEUnisci();
      if (!mounted) {
        return;
      }
      if (stato.appenaAcceduto) {
        _mostraMessaggio(
          errore == null
              ? 'Accesso eseguito. I compleanni sono salvati nel cloud.'
              : _testoErroreCloud(errore),
        );
      }
    }
    if (stato.erroreAccesso != null) {
      _mostraMessaggio(_testoErroreCloud(stato.erroreAccesso!));
    }
  }

  Future<String?> _scaricaEUnisci() async {
    final risultato = await _cloud.scarica();
    if (!risultato.ok || risultato.compleanni == null) {
      final errore = risultato.errore ?? 'errore';
      if (errore == 'sessione' && mounted) {
        setState(() => _utente = null);
      }
      return errore;
    }
    final locale = widget.repository.carica();
    final uniti = CloudService.unisci(locale, risultato.compleanni!);
    try {
      await widget.repository.salva(uniti);
    } catch (_) {
      return 'salvataggio';
    }
    if (!mounted) {
      return null;
    }
    setState(() => _compleanni = uniti);
    await _sincronizzaNotifiche(uniti);
    return _cloud.salva(uniti);
  }

  Future<void> _dopoAccesso() async {
    final stato = await _cloud.stato();
    if (!mounted) {
      return;
    }
    if (stato.connesso && stato.email != null) {
      setState(
        () => _utente = CloudUtente(
          email: stato.email!,
          fornitore: stato.fornitore ?? 'email',
        ),
      );
    }
    final errore = await _scaricaEUnisci();
    if (!mounted) {
      return;
    }
    setState(() => _cloudOccupato = false);
    _mostraMessaggio(
      errore == null
          ? 'Accesso eseguito. I compleanni sono salvati nel cloud.'
          : _testoErroreCloud(errore),
    );
  }

  Future<void> _accediGoogle() async {
    if (_cloudOccupato) {
      return;
    }
    setState(() => _cloudOccupato = true);
    final errore = await _cloud.accediConGoogle();
    if (!mounted) {
      return;
    }
    if (errore != null) {
      setState(() => _cloudOccupato = false);
      _mostraMessaggio(_testoErroreCloud(errore));
      return;
    }
    await _dopoAccesso();
  }

  Future<void> _apriAccessoEmail() async {
    if (_cloudOccupato) {
      return;
    }
    final credenziali = await mostraDialogoCredenziali(context);
    if (credenziali == null || !mounted) {
      return;
    }
    setState(() => _cloudOccupato = true);
    final errore = credenziali.registra
        ? await _cloud.registra(credenziali.email, credenziali.password)
        : await _cloud.accediConEmail(credenziali.email, credenziali.password);
    if (!mounted) {
      return;
    }
    if (errore != null) {
      setState(() => _cloudOccupato = false);
      _mostraMessaggio(_testoErroreCloud(errore));
      return;
    }
    await _dopoAccesso();
  }

  Future<void> _esci() async {
    if (_cloudOccupato) {
      return;
    }
    setState(() => _cloudOccupato = true);
    await _cloud.esci();
    if (!mounted) {
      return;
    }
    setState(() {
      _utente = null;
      _cloudOccupato = false;
    });
    _mostraMessaggio(
      'Accesso terminato. I compleanni restano su questo telefono.',
    );
  }

  Future<void> _sincronizzaCloudOra() async {
    if (_cloudOccupato || _utente == null) {
      return;
    }
    setState(() => _cloudOccupato = true);
    final errore = await _scaricaEUnisci();
    if (!mounted) {
      return;
    }
    setState(() => _cloudOccupato = false);
    _mostraMessaggio(
      errore == null
          ? 'Compleanni sincronizzati con il cloud.'
          : _testoErroreCloud(errore),
    );
  }

  Future<String?> _salvaCloudLocale(List<Compleanno> lista) async {
    if (_utente == null) {
      return null;
    }
    final errore = await _cloud.salva(lista);
    if (errore == 'sessione' && mounted) {
      setState(() => _utente = null);
    }
    return errore;
  }

  String _testoErroreCloud(String codice) {
    switch (codice) {
      case 'google-non-configurato':
        return 'Accesso con Google non ancora attivo. Usa email e password.';
      case 'annullato':
        return 'Accesso con Google annullato.';
      case 'esiste':
        return 'Questa email è già registrata. Prova ad accedere.';
      case 'credenziali':
        return 'Email o password non corretti.';
      case 'email':
        return 'Inserisci un indirizzo email valido.';
      case 'password':
        return 'La password deve avere almeno 8 caratteri.';
      case 'sessione':
        return 'Accesso scaduto. Accedi di nuovo per salvare nel cloud.';
      case 'non-supportato':
        return 'Il cloud è disponibile solo nella versione web.';
      case 'rete':
        return 'Il cloud non risponde. Controlla la connessione.';
      default:
        return 'Non è stato possibile completare l\'operazione nel cloud. '
            'Riprova.';
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _carica(mostraCaricamento: false);
    }
  }

  Future<void> _carica({required bool mostraCaricamento}) async {
    final compleanni = widget.repository.carica();
    if (!mounted) {
      return;
    }
    setState(() {
      _compleanni = compleanni;
      if (mostraCaricamento) {
        _caricamento = false;
      }
    });
    await _sincronizzaNotifiche(compleanni);
  }

  /// Riprogramma le notifiche annuali per tutti i compleanni.
  ///
  /// Su Android e iOS serve a ritrovarle dopo un riavvio del telefono o un
  /// aggiornamento dell'app, e a togliere quelle dei compleanni disattivati.
  /// Sul web copia sottoscrizione ed elenco sul Worker delle notifiche push.
  Future<String> _sincronizzaNotifiche(List<Compleanno> compleanni) async {
    if (widget.notificationService.isWeb) {
      return widget.notificationService.sincronizzaNotificheWeb(compleanni);
    }
    for (final compleanno in compleanni) {
      await widget.notificationService.programma(compleanno);
    }
    return 'ok';
  }

  List<Compleanno> get _ordinati {
    final adesso = DateTime.now();
    final lista = <Compleanno>[..._compleanni];
    lista.sort((a, b) {
      final differenza =
          a.giorniAlProssimo(adesso).compareTo(b.giorniAlProssimo(adesso));
      if (differenza != 0) {
        return differenza;
      }
      return a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
    });
    return lista;
  }

  Future<void> _apriForm([Compleanno? esistente]) async {
    final risultato = await Navigator.of(context).push<Compleanno>(
      MaterialPageRoute<Compleanno>(
        builder: (context) => BirthdayFormScreen(
          esistente: esistente,
          calendarService: widget.calendarService,
          notificationService: widget.notificationService,
        ),
      ),
    );

    if (!mounted || risultato == null) {
      return;
    }

    final lista = <Compleanno>[..._compleanni];
    final indice = lista.indexWhere((elemento) => elemento.id == risultato.id);
    if (indice >= 0) {
      lista[indice] = risultato;
    } else {
      lista.add(risultato);
    }

    try {
      await widget.repository.salva(lista);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _mostraMessaggio('Non è stato possibile salvare il compleanno.');
      return;
    }

    if (!mounted) {
      return;
    }
    setState(() => _compleanni = lista);

    var esitoPush = 'ok';
    if (widget.notificationService.isWeb) {
      esitoPush = await _sincronizzaNotifiche(lista);
    }
    final erroreCloud = await _salvaCloudLocale(lista);
    if (!mounted) {
      return;
    }
    final avvisoPush = widget.notificationService.isWeb &&
        lista.any(
          (c) => c.notificaApp && c.promemoriaMinuti >= 0 && c.id == risultato.id,
        ) &&
        esitoPush != 'ok';

    if (avvisoPush) {
      _mostraMessaggio(
        'Compleanno salvato, ma la notifica non è stata inviata al server. '
        'Controlla la connessione e riprova.',
      );
    } else if (erroreCloud != null) {
      _mostraMessaggio(
        'Compleanno salvato, ma il cloud non è stato aggiornato. '
        'Controlla la connessione.',
      );
    } else if (widget.calendarService.isWeb && risultato.nelCalendario) {
      _mostraMessaggio(
        'Compleanno salvato. Apri il file .ics scaricato per aggiungerlo '
        'al Calendario.',
      );
    } else {
      _mostraMessaggio(
        risultato.nelCalendario
            ? 'Compleanno salvato e aggiunto al calendario.'
            : 'Compleanno salvato.',
      );
    }
  }

  Future<void> _elimina(Compleanno compleanno) async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Eliminare il compleanno?'),
        content: Text(
          compleanno.nelCalendario && !widget.calendarService.isWeb
              ? '${compleanno.nome} verrà eliminato dall\'app e anche dal '
                  'calendario del telefono.'
              : '${compleanno.nome} verrà eliminato dall\'app.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );

    if (conferma != true || !mounted) {
      return;
    }

    if (compleanno.eventId != null) {
      try {
        await widget.calendarService.eliminaEvento(compleanno.eventId!);
      } on CalendarException catch (errore) {
        if (!mounted) {
          return;
        }
        final procedi = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(Icons.event_busy),
            title: const Text('Evento non rimosso'),
            content: Text(
              '${errore.messaggio}\n\n'
              'Vuoi eliminare comunque il compleanno dall\'app? '
              'L\'evento potrebbe restare nel calendario.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Elimina dall\'app'),
              ),
            ],
          ),
        );
        if (procedi != true || !mounted) {
          return;
        }
      }
    }

    final lista =
        _compleanni.where((elemento) => elemento.id != compleanno.id).toList();
    try {
      await widget.notificationService.annulla(compleanno.id);
    } catch (_) {
      // La notifica potrebbe non essere presente: si prosegue comunque.
    }
    try {
      await widget.repository.salva(lista);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _mostraMessaggio('Non è stato possibile eliminare il compleanno.');
      return;
    }

    if (!mounted) {
      return;
    }
    setState(() => _compleanni = lista);
    var messaggio = 'Compleanno eliminato.';
    if (widget.notificationService.isWeb) {
      final esito = await _sincronizzaNotifiche(lista);
      if (esito == 'errore') {
        messaggio = 'Compleanno eliminato, ma il server delle notifiche non è '
            'stato aggiornato. Controlla la connessione.';
      }
    }
    final erroreCloud = await _salvaCloudLocale(lista);
    if (!mounted) {
      return;
    }
    if (erroreCloud != null) {
      messaggio = 'Compleanno eliminato, ma il cloud non è stato aggiornato. '
          'Controlla la connessione.';
    }
    _mostraMessaggio(messaggio);
  }

  void _mostraMessaggio(String messaggio) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(messaggio)));
  }

  void _mostraComeFunziona() {
    final web = widget.calendarService.isWeb;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.event_repeat, size: 36),
        title: const Text('Sempre nel calendario'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const _RigaInfo(
                icona: Icons.edit_calendar_outlined,
                testo: 'Aggiungi il nome e la data del compleanno.',
              ),
              const SizedBox(height: 14),
              _RigaInfo(
                icona: Icons.event_repeat,
                testo: web
                    ? 'L\'app prepara un evento .ics che si ripete '
                        'automaticamente ogni anno.'
                    : 'L\'app crea un evento nel calendario del telefono '
                        'che si ripete automaticamente ogni anno.',
              ),
              const SizedBox(height: 14),
              const _RigaInfo(
                icona: Icons.notifications_active_outlined,
                testo: 'Scegli il promemoria: il calendario ti avviserà '
                    'senza che tu debba reinserirlo ogni anno.',
              ),
              const SizedBox(height: 14),
              _RigaInfo(
                icona: Icons.lock_outline,
                testo: web
                    ? 'Le date restano nel browser. Se accedi con Google o con '
                        'email e password, vengono salvate anche nel cloud '
                        '(Cloudflare) per ritrovarle su altri dispositivi. Il '
                        'file .ics si apre nel Calendario di iPhone. Se attivi '
                        'le notifiche web, nome, data e orario vengono inviati '
                        'allo stesso server per mandarti l\'avviso.'
                    : 'Le date restano sul telefono. L\'app chiede solo il '
                        'permesso di leggere e scrivere nel calendario. Se '
                        'accedi con Google o con email e password, i compleanni '
                        'vengono salvati anche nel cloud per ritrovarli su '
                        'altri dispositivi.',
              ),
              if (web) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  children: <Widget>[
                    TextButton(
                      onPressed: () {
                        privacy.apriInformativaPrivacy();
                      },
                      child: const Text('Informativa sulla privacy'),
                    ),
                    TextButton(
                      onPressed: () {
                        privacy.apriTerminiServizio();
                      },
                      child: const Text('Termini di servizio'),
                    ),
                  ],
                ),
              ],
            ],
          ),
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

  @override
  Widget build(BuildContext context) {
    final adesso = DateTime.now();
    final ordinati = _ordinati;
    final prossimo = ordinati.isEmpty ? null : ordinati.first;
    final nelCalendario =
        _compleanni.where((compleanno) => compleanno.nelCalendario).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Compleanni'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Come funziona',
            onPressed: _mostraComeFunziona,
            icon: const Icon(Icons.info_outline),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _apriForm(),
        icon: const Icon(Icons.add),
        label: const Text('Aggiungi'),
      ),
      body: _caricamento
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _carica(mostraCaricamento: false),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 112),
                children: <Widget>[
                  _HeroCompleanno(
                    prossimo: prossimo,
                    adesso: adesso,
                    onTap: prossimo == null
                        ? () => _apriForm()
                        : () => _apriForm(prossimo),
                  ),
                  if (_cloud.supportato) ...<Widget>[
                    const SizedBox(height: 14),
                    CloudAccountCard(
                      utente: _utente,
                      occupato: _cloudOccupato,
                      onGoogle: _accediGoogle,
                      onEmail: _apriAccessoEmail,
                      onEsci: _esci,
                      onSincronizza: _sincronizzaCloudOra,
                    ),
                  ],
                  if (ordinati.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        _Statistica(
                          icona: Icons.cake_outlined,
                          testo: ordinati.length == 1
                              ? '1 compleanno'
                              : '${ordinati.length} compleanni',
                        ),
                        _Statistica(
                          icona: Icons.event_available,
                          testo: nelCalendario == 1
                              ? '1 nel calendario'
                              : '$nelCalendario nel calendario',
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _BannerCalendario(
                      tuttiSincronizzati: nelCalendario == ordinati.length &&
                          ordinati.isNotEmpty,
                      web: widget.calendarService.isWeb,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: <Widget>[
                        Text(
                          'Prossimi compleanni',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                        ),
                        const Spacer(),
                        Text(
                          '${ordinati.length}',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final compleanno in ordinati)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: BirthdayCard(
                          compleanno: compleanno,
                          adesso: adesso,
                          onTap: () => _apriForm(compleanno),
                          onElimina: () => _elimina(compleanno),
                        ),
                      ),
                  ] else ...<Widget>[
                    const SizedBox(height: 22),
                    _StatoVuoto(
                      onAggiungi: () => _apriForm(),
                      web: widget.calendarService.isWeb,
                    ),
                  ],
                  if (widget.calendarService.isWeb) ...<Widget>[
                    const SizedBox(height: 12),
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        children: <Widget>[
                          TextButton(
                            onPressed: () {
                              privacy.apriInformativaPrivacy();
                            },
                            child: const Text('Informativa sulla privacy'),
                          ),
                          TextButton(
                            onPressed: () {
                              privacy.apriTerminiServizio();
                            },
                            child: const Text('Termini di servizio'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _HeroCompleanno extends StatelessWidget {
  const _HeroCompleanno({
    required this.prossimo,
    required this.adesso,
    required this.onTap,
  });

  final Compleanno? prossimo;
  final DateTime adesso;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final compleanno = prossimo;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFFE85D75), Color(0xFFF59E5B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFFE85D75).withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -45,
            right: -30,
            child: _CerchioDecorativo(dimensione: 150),
          ),
          Positioned(
            bottom: -65,
            right: 55,
            child: _CerchioDecorativo(dimensione: 130),
          ),
          Positioned(
            top: 20,
            right: 20,
            child: Icon(
              Icons.cake_rounded,
              color: Colors.white.withValues(alpha: 0.16),
              size: 78,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.auto_awesome,
                        color: Colors.white,
                        size: 14,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'IL PROSSIMO COMPLEANNO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (compleanno == null) ...<Widget>[
                  const Text(
                    'Inizia da qui',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Aggiungi il primo compleanno: il calendario penserà a ricordartelo ogni anno.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                ] else ...<Widget>[
                  Text(
                    compleanno.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _sottotitolo(compleanno),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      _PillChiara(
                        icona: Icons.schedule,
                        testo: _testoGiorni(
                          compleanno.giorniAlProssimo(adesso),
                        ),
                      ),
                      if (compleanno.nelCalendario) ...<Widget>[
                        const SizedBox(width: 8),
                        const _PillChiara(
                          icona: Icons.event_repeat,
                          testo: 'Ogni anno',
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                TextButton.icon(
                  onPressed: onTap,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  icon: Icon(
                    compleanno == null ? Icons.add : Icons.edit_outlined,
                    size: 18,
                  ),
                  label: Text(
                    compleanno == null ? 'Aggiungi compleanno' : 'Modifica',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _sottotitolo(Compleanno compleanno) {
    final eta = compleanno.etaCheCompie(adesso);
    if (eta == null) {
      return compleanno.dataEstesa;
    }
    return '${compleanno.dataEstesa} · compie $eta anni';
  }

  String _testoGiorni(int giorni) {
    if (giorni == 0) {
      return 'Oggi!';
    }
    if (giorni == 1) {
      return 'Domani';
    }
    return 'Tra $giorni giorni';
  }
}

class _CerchioDecorativo extends StatelessWidget {
  const _CerchioDecorativo({required this.dimensione});

  final double dimensione;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: dimensione,
      height: dimensione,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.10),
      ),
    );
  }
}

class _PillChiara extends StatelessWidget {
  const _PillChiara({required this.icona, required this.testo});

  final IconData icona;
  final String testo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icona, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            testo,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Statistica extends StatelessWidget {
  const _Statistica({required this.icona, required this.testo});

  final IconData icona;
  final String testo;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: schema.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icona, size: 15, color: schema.primary),
          const SizedBox(width: 6),
          Text(
            testo,
            style: TextStyle(
              color: schema.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerCalendario extends StatelessWidget {
  const _BannerCalendario({
    required this.tuttiSincronizzati,
    required this.web,
  });

  final bool tuttiSincronizzati;
  final bool web;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: schema.tertiaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            tuttiSincronizzati ? Icons.event_available : Icons.sync_problem,
            color: schema.onTertiaryContainer,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tuttiSincronizzati
                  ? (web
                      ? 'Tutti i compleanni sono stati esportati: il promemoria si ripete ogni anno.'
                      : 'Tutti i compleanni sono collegati al calendario: il promemoria si ripete ogni anno.')
                  : (web
                      ? 'Tocca un compleanno e attiva «Aggiungi al calendario» per scaricare il file .ics.'
                      : 'Tocca un compleanno e attiva «Aggiungi al calendario» per ricevere il promemoria ogni anno.'),
              style: TextStyle(
                color: schema.onTertiaryContainer,
                fontSize: 12.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatoVuoto extends StatelessWidget {
  const _StatoVuoto({required this.onAggiungi, required this.web});

  final VoidCallback onAggiungi;
  final bool web;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: schema.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: schema.outlineVariant),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: schema.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.cake_outlined,
              size: 38,
              color: schema.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Nessun compleanno ancora',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            web
                ? 'Salva la prima data: scaricherai un file .ics con un evento che si ripete ogni anno.'
                : 'Salva la prima data. L\'app creerà un evento nel calendario del telefono che si ripete ogni anno.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: schema.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onAggiungi,
            icon: const Icon(Icons.add),
            label: const Text('Aggiungi il primo compleanno'),
          ),
        ],
      ),
    );
  }
}

class _RigaInfo extends StatelessWidget {
  const _RigaInfo({required this.icona, required this.testo});

  final IconData icona;
  final String testo;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icona, size: 20, color: schema.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(testo)),
      ],
    );
  }
}
