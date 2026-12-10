import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/partita.dart';

/// Esito del dialogo di una partita: salvata oppure da eliminare.
sealed class EsitoDialogPartita {
  const EsitoDialogPartita();
}

class PartitaSalvata extends EsitoDialogPartita {
  const PartitaSalvata(this.partita);

  final Partita partita;
}

class PartitaDaEliminare extends EsitoDialogPartita {
  const PartitaDaEliminare(this.partita);

  final Partita partita;
}

/// Mostra il dialogo per creare o modificare una partita arbitrata.
/// Restituisce l'esito scelto, oppure null se annullato.
Future<EsitoDialogPartita?> mostraDialogPartita(
  BuildContext context, {
  Partita? esistente,
}) {
  return showDialog<EsitoDialogPartita>(
    context: context,
    builder: (_) => _DialogPartita(esistente: esistente),
  );
}

class _DialogPartita extends StatefulWidget {
  const _DialogPartita({this.esistente});

  final Partita? esistente;

  @override
  State<_DialogPartita> createState() => _DialogPartitaState();
}

class _DialogPartitaState extends State<_DialogPartita> {
  static final DateFormat _formatoData = DateFormat('dd/MM/yyyy');

  late final TextEditingController _descrizioneController;
  late final TextEditingController _importoController;
  late DateTime _data;
  late bool _pagata;
  String? _erroreDescrizione;
  String? _erroreImporto;

  @override
  void initState() {
    super.initState();
    final esistente = widget.esistente;
    _descrizioneController = TextEditingController(
      text: esistente?.descrizione ?? '',
    );
    _importoController = TextEditingController(
      text: esistente == null
          ? ''
          : esistente.compenso.toStringAsFixed(2).replaceAll('.', ','),
    );
    _data = esistente?.data ?? DateTime.now();
    _pagata = esistente?.pagata ?? false;
  }

  @override
  void dispose() {
    _descrizioneController.dispose();
    _importoController.dispose();
    super.dispose();
  }

  Future<void> _scegliData() async {
    final scelta = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Scegli la data della partita',
    );
    if (scelta != null && mounted) {
      setState(() => _data = scelta);
    }
  }

  void _salva() {
    final descrizione = _descrizioneController.text.trim();
    final importo = double.tryParse(
      _importoController.text.trim().replaceAll(',', '.'),
    );

    var valido = true;
    if (descrizione.isEmpty) {
      _erroreDescrizione = 'Indica la partita';
      valido = false;
    }
    if (importo == null || importo <= 0) {
      _erroreImporto = 'Inserisci un compenso valido';
      valido = false;
    }
    if (!valido) {
      setState(() {});
      return;
    }

    Navigator.of(context).pop(
      PartitaSalvata(
        Partita(
          id: widget.esistente?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          descrizione: descrizione,
          data: _data,
          compenso: double.parse(importo!.toStringAsFixed(2)),
          pagata: _pagata,
        ),
      ),
    );
  }

  Future<void> _elimina() async {
    final esistente = widget.esistente;
    if (esistente == null) {
      return;
    }

    final conferma = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminare la partita?'),
        content: Text(
          '"${esistente.descrizione}" verrà rimossa definitivamente.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (conferma == true && mounted) {
      Navigator.of(context).pop(PartitaDaEliminare(esistente));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.esistente == null ? 'Nuova partita' : 'Modifica partita',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _descrizioneController,
              autofocus: widget.esistente == null,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Partita',
                hintText: 'Es. Campionato U17 – Team A vs Team B',
                errorText: _erroreDescrizione,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                if (_erroreDescrizione != null) {
                  setState(() => _erroreDescrizione = null);
                }
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _importoController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: 'Compenso',
                prefixText: '€ ',
                errorText: _erroreImporto,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                if (_erroreImporto != null) {
                  setState(() => _erroreImporto = null);
                }
              },
              onSubmitted: (_) => _salva(),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Data'),
              subtitle: Text(_formatoData.format(_data)),
              trailing: TextButton(
                onPressed: _scegliData,
                child: const Text('Cambia'),
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              value: _pagata,
              onChanged: (valore) {
                setState(() => _pagata = valore);
              },
              title: const Text('Compenso ricevuto'),
              subtitle: const Text(
                'Attiva quando ti hanno pagato la partita.',
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        if (widget.esistente != null)
          TextButton(
            onPressed: _elimina,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Elimina'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: _salva,
          child: Text(widget.esistente == null ? 'Aggiungi' : 'Salva'),
        ),
      ],
    );
  }
}
