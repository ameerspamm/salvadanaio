import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/partita.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../widgets/dialog_partita.dart';

enum _FiltroPartite { tutte, daRicevere, ricevute }

/// Sezione "Arbitro": elenco delle partite con compenso e stato del pagamento.
class ArbitroScreen extends StatefulWidget {
  const ArbitroScreen({super.key, required this.repository});

  final Repository repository;

  @override
  State<ArbitroScreen> createState() => _ArbitroScreenState();
}

class _ArbitroScreenState extends State<ArbitroScreen> {
  static final NumberFormat _formato = NumberFormat.currency(
    locale: 'it_IT',
    symbol: '€',
  );
  static final DateFormat _formatoData = DateFormat('dd/MM/yyyy');

  List<Partita> _partite = const <Partita>[];
  _FiltroPartite _filtro = _FiltroPartite.tutte;
  bool _caricato = false;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  void _carica() {
    final partite = widget.repository.caricaPartite();
    if (!mounted) {
      return;
    }
    setState(() {
      _partite = partite;
      _caricato = true;
    });
  }

  double get _totaleCompensi =>
      _partite.fold(0.0, (totale, partita) => totale + partita.compenso);

  double get _totaleRicevuti => _partite
      .where((partita) => partita.pagata)
      .fold(0.0, (totale, partita) => totale + partita.compenso);

  double get _totaleDaRicevere => _totaleCompensi - _totaleRicevuti;

  int get _numeroDaRicevere =>
      _partite.where((partita) => !partita.pagata).length;

  List<Partita> get _partiteFiltrate {
    switch (_filtro) {
      case _FiltroPartite.tutte:
        return _partite;
      case _FiltroPartite.daRicevere:
        return _partite.where((partita) => !partita.pagata).toList();
      case _FiltroPartite.ricevute:
        return _partite.where((partita) => partita.pagata).toList();
    }
  }

  Future<void> _nuovaPartita() async {
    final esito = await mostraDialogPartita(context);
    if (esito is! PartitaSalvata) {
      return;
    }
    await widget.repository.aggiungiPartita(esito.partita);
    _carica();
  }

  Future<void> _modificaPartita(Partita partita) async {
    final esito = await mostraDialogPartita(context, esistente: partita);
    if (esito is PartitaSalvata) {
      await widget.repository.aggiornaPartita(esito.partita);
      _carica();
    } else if (esito is PartitaDaEliminare) {
      await _eliminaPartita(esito.partita);
    }
  }

  Future<void> _cambiaStato(Partita partita) async {
    final aggiornata = partita.copiaCon(pagata: !partita.pagata);
    await widget.repository.aggiornaPartita(aggiornata);
    _carica();

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          aggiornata.pagata
              ? 'Compenso segnato come ricevuto'
              : 'Compenso segnato come da ricevere',
        ),
      ),
    );
  }

  Future<bool> _chiediConferma(Partita partita) async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminare la partita?'),
        content: Text('"${partita.descrizione}" verrà rimossa definitivamente.'),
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

  Future<void> _eliminaPartita(Partita partita) async {
    await widget.repository.eliminaPartita(partita.id);
    _carica();

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Partita eliminata')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Arbitro')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuovaPartita,
        tooltip: 'Nuova partita',
        icon: const Icon(Icons.add),
        label: const Text('Nuova partita'),
      ),
      body: !_caricato
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: <Widget>[
                _cardRiepilogo(context),
                const SizedBox(height: 16),
                _filtri(context),
                const SizedBox(height: 12),
                if (_partite.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Tocca una partita per modificarla o eliminarla '
                      '(oppure scorri a sinistra).',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_partiteFiltrate.isEmpty)
                  _statoVuoto(context)
                else
                  ..._partiteFiltrate.map(
                    (partita) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _rigaPartita(context, partita),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _cardRiepilogo(BuildContext context) {
    final testi = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFFFF8F00), Color(0xFFE65100)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.sports_soccer, color: Colors.white70, size: 18),
              const SizedBox(width: 8),
              Text(
                'Compensi arbitro',
                style: testi.titleSmall?.copyWith(
                  color: Colors.white70,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formato.format(_totaleCompensi),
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
                child: _riepilogo(
                  etichetta: 'Ricevuti',
                  valore: _formato.format(_totaleRicevuti),
                  icona: Icons.check_circle_outline,
                ),
              ),
              Container(width: 1, height: 34, color: Colors.white24),
              Expanded(
                child: _riepilogo(
                  etichetta: 'Da ricevere',
                  valore: _formato.format(_totaleDaRicevere),
                  icona: Icons.schedule,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _riepilogo({
    required String etichetta,
    required String valore,
    required IconData icona,
  }) {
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
                  valore,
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

  Widget _filtri(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _chip('Tutte (${_partite.length})', _FiltroPartite.tutte),
        _chip('Da ricevere ($_numeroDaRicevere)', _FiltroPartite.daRicevere),
        _chip(
          'Ricevute (${_partite.length - _numeroDaRicevere})',
          _FiltroPartite.ricevute,
        ),
      ],
    );
  }

  Widget _chip(String etichetta, _FiltroPartite filtro) {
    return ChoiceChip(
      label: Text(etichetta),
      selected: _filtro == filtro,
      onSelected: (_) => setState(() => _filtro = filtro),
    );
  }

  Widget _rigaPartita(BuildContext context, Partita partita) {
    final schema = Theme.of(context).colorScheme;
    final colore = partita.pagata ? AppTheme.entrata : const Color(0xFFEF6C00);

    return Dismissible(
      key: ValueKey<String>(partita.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _chiediConferma(partita),
      onDismissed: (_) => _eliminaPartita(partita),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: AppTheme.uscita,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: Material(
        color: schema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          onTap: () => _modificaPartita(partita),
          leading: CircleAvatar(
            backgroundColor: colore.withAlpha(40),
            foregroundColor: colore,
            child: const Icon(Icons.sports_soccer),
          ),
          title: Text(
            partita.descrizione,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '${_formatoData.format(partita.data)} · '
            '${partita.pagata ? 'Ricevuta' : 'Da ricevere'}',
            style: TextStyle(
              color: partita.pagata ? AppTheme.entrata : colore,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 90),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _formato.format(partita.compenso),
                    style: TextStyle(
                      color: colore,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _cambiaStato(partita),
                tooltip: partita.pagata
                    ? 'Segna come da ricevere'
                    : 'Segna come ricevuta',
                icon: Icon(
                  partita.pagata
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: colore,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statoVuoto(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final filtrato = _filtro != _FiltroPartite.tutte;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: <Widget>[
          Icon(Icons.sports_soccer, size: 64, color: schema.outline),
          const SizedBox(height: 12),
          Text(
            filtrato ? 'Nessuna partita in questo filtro' : 'Nessuna partita',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            filtrato
                ? 'Cambia filtro per vedere le altre partite.'
                : 'Aggiungi la tua prima partita con il compenso: potrai '
                    'segnarla come ricevuta quando ti pagano.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (!filtrato) ...<Widget>[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _nuovaPartita,
              icon: const Icon(Icons.add),
              label: const Text('Aggiungi partita'),
            ),
          ],
        ],
      ),
    );
  }
}
