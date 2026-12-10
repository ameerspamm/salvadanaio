import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/movimento.dart';
import '../models/salvadanaio.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../widgets/card_saldo.dart';
import '../widgets/dialog_salvadanaio.dart';
import '../widgets/movimento_tile.dart';
import 'aggiungi_movimento_screen.dart';

/// Dettaglio di un salvadanaio: saldo, pulsanti e movimenti.
class SalvadanaioScreen extends StatefulWidget {
  const SalvadanaioScreen({
    super.key,
    required this.repository,
    required this.salvadanaioId,
  });

  final Repository repository;
  final String salvadanaioId;

  @override
  State<SalvadanaioScreen> createState() => _SalvadanaioScreenState();
}

class _SalvadanaioScreenState extends State<SalvadanaioScreen> {
  static final NumberFormat _formato = NumberFormat.currency(
    locale: 'it_IT',
    symbol: '€',
  );
  static final DateFormat _formatoData = DateFormat('dd/MM/yyyy');

  Salvadanaio? _salvadanaio;
  List<Movimento> _movimenti = const <Movimento>[];
  bool _caricato = false;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    final dati = widget.repository.carica();

    Salvadanaio? trovato;
    for (final salvadanaio in dati.salvadanai) {
      if (salvadanaio.id == widget.salvadanaioId) {
        trovato = salvadanaio;
        break;
      }
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _salvadanaio = trovato;
      _movimenti = dati.movimenti
          .where((m) => m.salvadanaioId == widget.salvadanaioId)
          .toList();
      _caricato = true;
    });

    if (trovato == null) {
      Navigator.of(context).pop();
    }
  }

  double get _saldo =>
      _movimenti.fold(0.0, (totale, m) => totale + m.importoConSegno);

  double get _entrate => _movimenti
      .where((m) => m.isEntrata)
      .fold(0.0, (totale, m) => totale + m.importo);

  double get _uscite => _movimenti
      .where((m) => !m.isEntrata)
      .fold(0.0, (totale, m) => totale + m.importo);

  Future<void> _inserisci({required bool entrata}) async {
    final salvadanaio = _salvadanaio;
    if (salvadanaio == null) {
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

    await widget.repository.aggiungiMovimento(movimento);
    await _carica();
  }

  Future<void> _eliminaMovimento(Movimento movimento) async {
    setState(() {
      _movimenti = _movimenti.where((m) => m.id != movimento.id).toList();
    });

    await widget.repository.eliminaMovimento(movimento.id);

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

  Future<void> _rinomina() async {
    final salvadanaio = _salvadanaio;
    if (salvadanaio == null) {
      return;
    }

    final risultato = await mostraDialogSalvadanaio(
      context,
      esistente: salvadanaio,
    );
    if (risultato == null) {
      return;
    }

    final aggiornato = salvadanaio.copiaCon(
      nome: risultato.nome,
      colore: risultato.colore,
    );
    await widget.repository.aggiornaSalvadanaio(aggiornato);

    if (!mounted) {
      return;
    }
    setState(() => _salvadanaio = aggiornato);
  }

  Future<void> _eliminaSalvadanaio() async {
    final salvadanaio = _salvadanaio;
    if (salvadanaio == null) {
      return;
    }

    final conferma = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Eliminare "${salvadanaio.nome}"?'),
        content: const Text(
          'Verranno eliminati anche tutti i movimenti di questo salvadanaio.',
        ),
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
    if (conferma != true) {
      return;
    }

    await widget.repository.eliminaSalvadanaio(salvadanaio.id);

    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final salvadanaio = _salvadanaio;

    return Scaffold(
      appBar: AppBar(
        title: Text(salvadanaio?.nome ?? 'Salvadanaio'),
        actions: <Widget>[
          PopupMenuButton<String>(
            tooltip: 'Opzioni salvadanaio',
            onSelected: (valore) {
              if (valore == 'rinomina') {
                _rinomina();
              } else if (valore == 'elimina') {
                _eliminaSalvadanaio();
              }
            },
            itemBuilder: (context) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'rinomina',
                child: Text('Rinomina'),
              ),
              PopupMenuItem<String>(
                value: 'elimina',
                child: Text('Elimina salvadanaio'),
              ),
            ],
          ),
        ],
      ),
      body: !_caricato || salvadanaio == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Column(
                    children: <Widget>[
                      CardSaldo(
                        titolo: 'Saldo',
                        saldo: _saldo,
                        entrate: _entrate,
                        uscite: _uscite,
                        colori: <Color>[
                          Color(salvadanaio.colore),
                          Color.lerp(
                                Color(salvadanaio.colore),
                                Colors.black,
                                0.35,
                              )!,
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(child: _pulsante(entrata: true)),
                          const SizedBox(width: 12),
                          Expanded(child: _pulsante(entrata: false)),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _intestazione(context),
                    ],
                  ),
                ),
                Expanded(child: _listaMovimenti(context)),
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

  Widget _intestazione(BuildContext context) {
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
                Icons.receipt_long_outlined,
                size: 56,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                'Nessun movimento',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Aggiungi la prima entrata o uscita con i pulsanti qui sopra.',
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
          onDismissed: (_) => _eliminaMovimento(movimento),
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
            importoFormattato: _formato.format(movimento.importo),
            dataFormattata: _formatoData.format(movimento.data),
            onElimina: () async {
              if (await _chiediConferma(movimento)) {
                await _eliminaMovimento(movimento);
              }
            },
          ),
        );
      },
    );
  }
}
