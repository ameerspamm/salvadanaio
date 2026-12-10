import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/partita.dart';

/// Mostra il dialogo per creare o modificare una partita arbitrata.
/// Restituisce la partita compilata, oppure null se annullato.
Future<Partita?> mostraDialogPartita(
  BuildContext context, {
  Partita? esistente,
}) async {
  final descrizioneController = TextEditingController(
    text: esistente?.descrizione ?? '',
  );
  final importoController = TextEditingController(
    text: esistente == null
        ? ''
        : esistente.compenso.toStringAsFixed(2).replaceAll('.', ','),
  );
  final formatoData = DateFormat('dd/MM/yyyy');

  var data = esistente?.data ?? DateTime.now();
  var pagata = esistente?.pagata ?? false;
  String? erroreDescrizione;
  String? erroreImporto;

  final risultato = await showDialog<Partita>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (dialogContext, setStateDialogo) {
          Future<void> scegliData() async {
            final scelta = await showDatePicker(
              context: dialogContext,
              initialDate: data,
              firstDate: DateTime(2000),
              lastDate: DateTime.now().add(const Duration(days: 365)),
              helpText: 'Scegli la data della partita',
            );
            if (scelta != null) {
              setStateDialogo(() => data = scelta);
            }
          }

          void salva() {
            final descrizione = descrizioneController.text.trim();
            final importo = double.tryParse(
              importoController.text.trim().replaceAll(',', '.'),
            );

            var valido = true;
            if (descrizione.isEmpty) {
              erroreDescrizione = 'Indica la partita';
              valido = false;
            }
            if (importo == null || importo <= 0) {
              erroreImporto = 'Inserisci un compenso valido';
              valido = false;
            }
            if (!valido) {
              setStateDialogo(() {});
              return;
            }

            Navigator.of(dialogContext).pop(
              Partita(
                id: esistente?.id ??
                    DateTime.now().microsecondsSinceEpoch.toString(),
                descrizione: descrizione,
                data: data,
                compenso: double.parse(importo!.toStringAsFixed(2)),
                pagata: pagata,
              ),
            );
          }

          return AlertDialog(
            title: Text(
              esistente == null ? 'Nuova partita' : 'Modifica partita',
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    controller: descrizioneController,
                    autofocus: esistente == null,
                    maxLength: 60,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Partita',
                      hintText: 'Es. Campionato U17 – Team A vs Team B',
                      errorText: erroreDescrizione,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (_) {
                      if (erroreDescrizione != null) {
                        setStateDialogo(() => erroreDescrizione = null);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: importoController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Compenso',
                      prefixText: '€ ',
                      errorText: erroreImporto,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (_) {
                      if (erroreImporto != null) {
                        setStateDialogo(() => erroreImporto = null);
                      }
                    },
                    onSubmitted: (_) => salva(),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: const Icon(Icons.calendar_today_outlined),
                    title: const Text('Data'),
                    subtitle: Text(formatoData.format(data)),
                    trailing: TextButton(
                      onPressed: scegliData,
                      child: const Text('Cambia'),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    value: pagata,
                    onChanged: (valore) {
                      setStateDialogo(() => pagata = valore);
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
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: salva,
                child: Text(esistente == null ? 'Aggiungi' : 'Salva'),
              ),
            ],
          );
        },
      );
    },
  );

  descrizioneController.dispose();
  importoController.dispose();
  return risultato;
}
