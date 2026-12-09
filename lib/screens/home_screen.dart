import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/movimento.dart';
import '../services/movimenti_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/movimento_tile.dart';
import 'aggiungi_movimento_screen.dart';

/// Schermata principale: saldo totale, pulsanti rapidi e lista movimenti.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final NumberFormat _formatoImporto = NumberFormat.currency(
    locale: 'it_IT',
    symbol: '€',
  );
  final DateFormat _formatoData = DateFormat('dd/MM/yyyy');

  MovimentiRepository? _repository;
  List<Movimento> _movimenti = const <Movimento>[];
  bool _inCaricamento = true;

  @override
  void initState() {
    super.initState();
    _caricaDati();
  }

  Future<void> _caricaDati() async {
    final repository = await MovimentiRepository.crea();
    if (!mounted) {
      return;
    }
    setState(() {
      _repository = repository;
      _movimenti = repository.carica();
      _inCaricamento = false;
    });
  }

  double get _totaleEntrate => _movimenti
      .where((movimento) => movimento.isEntrata)
      .fold(0.0, (totale, movimento) => totale + movimento.importo);

  double get _totaleUscite => _movimenti
      .where((movimento) => !movimento.isEntrata)
      .fold(0.0, (totale, movimento) => totale + movimento.importo);

  double get _saldo => _totaleEntrate - _totaleUscite;

  Future<void> _apriInserimento({required bool entrata}) async {
    final repository = _repository;
    if (repository == null) {
      return;
    }

    final movimento = await Navigator.of(context).push<Movimento>(
      MaterialPageRoute<Movimento>(
        builder: (_) => AggiungiMovimentoScreen(entrata: entrata),
      ),
    );
    if (movimento == null) {
      return;
    }

    final aggiornati = <Movimento>[..._movimenti, movimento]
      ..sort((a, b) => b.data.compareTo(a.data));
    await repository.salva(aggiornati);

    if (!mounted) {
      return;
    }
    setState(() => _movimenti = aggiornati);
  }

  Future<void> _elimina(Movimento movimento) async {
    final aggiornati =
        _movimenti.where((esistente) => esistente.id != movimento.id).toList();

    // Aggiorna subito la UI (serve anche a Dismissible), poi salva.
    if (mounted) {
      setState(() => _movimenti = aggiornati);
    }

    await _repository?.salva(aggiornati);

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Movimento eliminato')),
    );
  }

  Future<bool> _chiediConferma(Movimento movimento) async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminare il movimento?'),
        content: Text('"${movimento.motivo}" verrà rimosso definitivamente.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.uscita),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    return conferma ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Salvadanaio')),
      body: _inCaricamento
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Column(
                    children: <Widget>[
                      _cardSaldo(context),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(child: _pulsanteMovimento(entrata: true)),
                          const SizedBox(width: 12),
                          Expanded(child: _pulsanteMovimento(entrata: false)),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _intestazioneLista(context),
                    ],
                  ),
                ),
                Expanded(child: _listaMovimenti(context)),
              ],
            ),
    );
  }

  Widget _cardSaldo(BuildContext context) {
    final testi = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF00695C), Color(0xFF2E7D32)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Saldo totale',
            style: testi.titleSmall?.copyWith(
              color: Colors.white70,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatoImporto.format(_saldo),
              style: testi.displaySmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _riepilogo('Entrate', _totaleEntrate, Icons.south_east),
              ),
              Container(width: 1, height: 34, color: Colors.white24),
              Expanded(
                child: _riepilogo('Uscite', _totaleUscite, Icons.north_east),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _riepilogo(String etichetta, double importo, IconData icona) {
    return Row(
      children: <Widget>[
        Icon(icona, color: Colors.white70, size: 18),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                etichetta,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _formatoImporto.format(importo),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pulsanteMovimento({required bool entrata}) {
    final colore = entrata ? AppTheme.entrata : AppTheme.uscita;

    return SizedBox(
      height: 68,
      child: FilledButton.icon(
        onPressed: () => _apriInserimento(entrata: entrata),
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

  Widget _intestazioneLista(BuildContext context) {
    final testi = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          'Movimenti',
          style: testi.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(
          _movimenti.length == 1
              ? '1 movimento'
              : '${_movimenti.length} movimenti',
          style: testi.bodySmall,
        ),
      ],
    );
  }

  Widget _listaMovimenti(BuildContext context) {
    if (_movimenti.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.savings_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                'Nessun movimento',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Tocca "Entrata" o "Uscita" per iniziare a tenere traccia '
                'dei tuoi risparmi.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: _movimenti.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (listContext, indice) {
        final movimento = _movimenti[indice];
        return Dismissible(
          key: ValueKey<String>(movimento.id),
          direction: DismissDirection.endToStart,
          confirmDismiss: (_) => _chiediConferma(movimento),
          onDismissed: (_) => _elimina(movimento),
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: AppTheme.uscita,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.delete_outline, color: Colors.white),
          ),
          child: MovimentoTile(
            movimento: movimento,
            importoFormattato: _formatoImporto.format(movimento.importo),
            dataFormattata: _formatoData.format(movimento.data),
            onElimina: () async {
              if (await _chiediConferma(movimento)) {
                await _elimina(movimento);
              }
            },
          ),
        );
      },
    );
  }
}
