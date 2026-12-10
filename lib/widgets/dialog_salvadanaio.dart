import 'package:flutter/material.dart';

import '../models/salvadanaio.dart';
import '../theme/app_theme.dart';

/// Mostra il dialogo per creare un nuovo salvadanaio o rinominarne uno
/// esistente. Restituisce nome e colore scelti, oppure null se annullato.
Future<({String nome, int colore})?> mostraDialogSalvadanaio(
  BuildContext context, {
  Salvadanaio? esistente,
}) async {
  final controller = TextEditingController(text: esistente?.nome ?? '');
  var coloreSelezionato =
      esistente?.colore ?? AppTheme.coloriSalvadanaio.first;
  String? errore;

  final risultato = await showDialog<({String nome, int colore})>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (dialogContext, setStateDialogo) {
          final schema = Theme.of(dialogContext).colorScheme;

          return AlertDialog(
            title: Text(
              esistente == null ? 'Nuovo salvadanaio' : 'Rinomina salvadanaio',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  controller: controller,
                  autofocus: true,
                  maxLength: 30,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Nome',
                    hintText: 'Es. Risparmio, Telefono…',
                    errorText: errore,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (_) {
                    if (errore != null) {
                      setStateDialogo(() => errore = null);
                    }
                  },
                  onSubmitted: (_) {
                    final nome = controller.text.trim();
                    if (nome.isEmpty) {
                      setStateDialogo(() => errore = 'Inserisci un nome');
                      return;
                    }
                    Navigator.of(dialogContext).pop((
                      nome: nome,
                      colore: coloreSelezionato,
                    ));
                  },
                ),
                const SizedBox(height: 8),
                Text('Colore', style: Theme.of(dialogContext).textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: AppTheme.coloriSalvadanaio.map((valore) {
                    final selezionato = coloreSelezionato == valore;
                    return GestureDetector(
                      onTap: () {
                        setStateDialogo(() => coloreSelezionato = valore);
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Color(valore),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selezionato
                                ? schema.onSurface
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: selezionato
                            ? const Icon(
                                Icons.check,
                                size: 18,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: () {
                  final nome = controller.text.trim();
                  if (nome.isEmpty) {
                    setStateDialogo(() => errore = 'Inserisci un nome');
                    return;
                  }
                  Navigator.of(dialogContext).pop((
                    nome: nome,
                    colore: coloreSelezionato,
                  ));
                },
                child: Text(esistente == null ? 'Crea' : 'Salva'),
              ),
            ],
          );
        },
      );
    },
  );

  controller.dispose();
  return risultato;
}
