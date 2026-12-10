import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/movimento.dart';
import '../models/partita.dart';
import '../models/salvadanaio.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../widgets/arbitro_card.dart';
import '../widgets/card_saldo.dart';
import '../widgets/dialog_salvadanaio.dart';
import '../widgets/salvadanaio_card.dart';
import 'aggiungi_movimento_screen.dart';
import 'arbitro_screen.dart';
import 'salvadanaio_screen.dart';

/// Schermata principale: saldo totale, pulsanti rapidi e lista dei salvadanai.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static final NumberFormat _formato = NumberFormat.currency(
    locale: 'it_IT',
    symbol: '€',
  );

  Repository? _repository;
  List<Salvadanaio> _salvadanai = const <Salvadanaio>[];
  List<Movimento> _movimenti = const <Movimento>[];
  List<Partita> _partite = const <Partita>[];
  bool _inCaricamento = true;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    final repository = _repository ?? await Repository.crea();
    final dati = repository.carica();
    if (!mounted) {
      return;
    }
    setState(() {
      _repository = repository;
      _salvadanai = dati.salvadanai;
      _movimenti = dati.movimenti;
      _partite = dati.partite;
      _inCaricamento = false;
    });
  }

  double _saldoDi(String salvadanaioId) => _movimenti
      .where((m) => m.salvadanaioId == salvadanaioId)
      .fold(0.0, (totale, m) => totale + m.importoConSegno);

  int _contaMovimenti(String salvadanaioId) =>
      _movimenti.where((m) => m.salvadanaioId == salvadanaioId).length;

  double get _saldoTotale =>
      _movimenti.fold(0.0, (totale, m) => totale + m.importoConSegno);

  double get _entrate => _movimenti
      .where((m) => m.isEntrata)
      .fold(0.0, (totale, m) => totale + m.importo);

  double get _uscite => _movimenti
      .where((m) => !m.isEntrata)
      .fold(0.0, (totale, m) => totale + m.importo);

  double get _compensiDaRicevere => _partite
      .where((partita) => !partita.pagata)
      .fold(0.0, (totale, partita) => totale + partita.compenso);

  Future<void> _creaSalvadanaio() async {
    final risultato = await mostraDialogSalvadanaio(context);
    final repository = _repository;
    if (risultato == null || repository == null) {
      return;
    }

    await repository.aggiungiSalvadanaio(
      Salvadanaio(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        nome: risultato.nome,
        colore: risultato.colore,
      ),
    );
    await _carica();
  }

  Future<void> _inserisci({required bool entrata}) async {
    final repository = _repository;
    if (repository == null) {
      return;
    }
    if (_salvadanai.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Crea prima un salvadanaio per registrare i movimenti.'),
        ),
      );
      return;
    }

    final salvadanaio = await _scegliSalvadanaio(entrata: entrata);
    if (salvadanaio == null || !mounted) {
      return;
    }

    final movimento = await Navigator.of(context).push<Movimento>(
      MaterialPageRoute<Movimento>(
        builder: (_) => AggiungiMovimentoScreen(
          entrata: entrata,
          salvadanaioId: salvadanaio.id,
          nomeSalvadanaio: salvadanaio.nome,
        ),
      ),
    );
    if (movimento == null) {
      return;
    }

    await repository.aggiungiMovimento(movimento);
    await _carica();
  }

  Future<Salvadanaio?> _scegliSalvadanaio({required bool entrata}) async {
    if (_salvadanai.length == 1) {
      return _salvadanai.first;
    }

    return showModalBottomSheet<Salvadanaio>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  entrata ? 'Dove metti l\'entrata?' : 'Da quale salvadanaio?',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              ..._salvadanai.map(
                (salvadanaio) => ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Color(salvadanaio.colore).withAlpha(40),
                    foregroundColor: Color(salvadanaio.colore),
                    child: const Icon(Icons.savings_outlined),
                  ),
                  title: Text(salvadanaio.nome),
                  trailing: Text(_formato.format(_saldoDi(salvadanaio.id))),
                  onTap: () => Navigator.of(sheetContext).pop(salvadanaio),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _apriSalvadanaio(Salvadanaio salvadanaio) async {
    final repository = _repository;
    if (repository == null) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SalvadanaioScreen(
          repository: repository,
          salvadanaioId: salvadanaio.id,
        ),
      ),
    );
    await _carica();
  }

  Future<void> _apriArbitro() async {
    final repository = _repository;
    if (repository == null) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ArbitroScreen(repository: repository),
      ),
    );
    await _carica();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('I miei salvadanai'),
        actions: <Widget>[
          IconButton(
            onPressed: _apriArbitro,
            tooltip: 'Arbitro',
            icon: const Icon(Icons.sports_soccer),
          ),
        ],
      ),
      floatingActionButton: _inCaricamento
          ? null
          : FloatingActionButton.extended(
              onPressed: _creaSalvadanaio,
              tooltip: 'Nuovo salvadanaio',
              icon: const Icon(Icons.add),
              label: const Text('Nuovo salvadanaio'),
            ),
      body: _inCaricamento
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: <Widget>[
                CardSaldo(
                  titolo: 'Saldo totale',
                  saldo: _saldoTotale,
                  entrate: _entrate,
                  uscite: _uscite,
                  colori: const <Color>[Color(0xFF00695C), Color(0xFF2E7D32)],
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(child: _pulsante(entrata: true)),
                    const SizedBox(width: 12),
                    Expanded(child: _pulsante(entrata: false)),
                  ],
                ),
                const SizedBox(height: 12),
                ArbitroCard(
                  numeroPartite: _partite.length,
                  daRicevere: _compensiDaRicevere,
                  onTap: _apriArbitro,
                ),
                const SizedBox(height: 20),
                if (_salvadanai.isEmpty)
                  _statoVuoto(context)
                else
                  ..._listaSalvadanai(context),
              ],
            ),
    );
  }

  Widget _pulsante({required bool entrata}) {
    final colore = entrata ? AppTheme.entrata : AppTheme.uscita;

    return SizedBox(
      height: 68,
      child: FilledButton.icon(
        onPressed: () => _inserisci(entrata: entrata),
        style: FilledButton.styleFrom(
          backgroundColor: colore,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        icon: Icon(entrata ? Icons.add : Icons.remove),
        label: Text(entrata ? 'Entrata' : 'Uscita'),
      ),
    );
  }

  List<Widget> _listaSalvadanai(BuildContext context) {
    final testi = Theme.of(context).textTheme;

    return <Widget>[
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            'Salvadanai',
            style: testi.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            _salvadanai.length == 1
                ? '1 salvadanaio'
                : '${_salvadanai.length} salvadanai',
            style: testi.bodySmall,
          ),
        ],
      ),
      const SizedBox(height: 8),
      ..._salvadanai.map(
        (salvadanaio) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SalvadanaioCard(
            salvadanaio: salvadanaio,
            saldo: _saldoDi(salvadanaio.id),
            numeroMovimenti: _contaMovimenti(salvadanaio.id),
            onTap: () => _apriSalvadanaio(salvadanaio),
          ),
        ),
      ),
    ];
  }

  Widget _statoVuoto(BuildContext context) {
    final schema = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: <Widget>[
          Icon(Icons.savings_outlined, size: 64, color: schema.outline),
          const SizedBox(height: 12),
          Text(
            'Nessun salvadanaio',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Crea il tuo primo salvadanaio: ad esempio "Risparmio", '
            '"Telefono" o "Vacanza".',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _creaSalvadanaio,
            icon: const Icon(Icons.add),
            label: const Text('Crea salvadanaio'),
          ),
        ],
      ),
    );
  }
}
