import 'package:flutter/material.dart';

import '../models/movimento.dart';
import '../models/partita.dart';
import '../models/salvadanaio.dart';
import '../services/repository.dart';
import '../widgets/arbitro_card.dart';
import '../widgets/dialog_salvadanaio.dart';
import '../widgets/salvadanaio_card.dart';
import 'arbitro_screen.dart';
import 'salvadanaio_screen.dart';

/// Schermata principale: elenco dei salvadanai e accesso alla sezione Arbitro.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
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
                if (_salvadanai.isEmpty)
                  _statoVuoto(context)
                else
                  ..._listaSalvadanai(context),
                const SizedBox(height: 16),
                ArbitroCard(
                  numeroPartite: _partite.length,
                  daRicevere: _compensiDaRicevere,
                  onTap: _apriArbitro,
                ),
              ],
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
