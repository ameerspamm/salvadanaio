import 'package:flutter/material.dart';

import '../models/salvadanaio.dart';
import '../theme/app_theme.dart';

/// Mostra il dialogo per creare un nuovo salvadanaio o rinominarne uno
/// esistente. Restituisce nome e colore scelti, oppure null se annullato.
Future<({String nome, int colore})?> mostraDialogSalvadanaio(
  BuildContext context, {
  Salvadanaio? esistente,
}) {
  return showDialog<({String nome, int colore})>(
    context: context,
    builder: (_) => _DialogSalvadanaio(esistente: esistente),
  );
}

class _DialogSalvadanaio extends StatefulWidget {
  const _DialogSalvadanaio({this.esistente});

  final Salvadanaio? esistente;

  @override
  State<_DialogSalvadanaio> createState() => _DialogSalvadanaioState();
}

class _DialogSalvadanaioState extends State<_DialogSalvadanaio> {
  late final TextEditingController _controller;
  late int _coloreSelezionato;
  String? _errore;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.esistente?.nome ?? '');
    _coloreSelezionato =
        widget.esistente?.colore ?? AppTheme.coloriSalvadanaio.first;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _conferma() {
    final nome = _controller.text.trim();
    if (nome.isEmpty) {
      setState(() => _errore = 'Inserisci un nome');
      return;
    }
    Navigator.of(context).pop((nome: nome, colore: _coloreSelezionato));
  }

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final esistente = widget.esistente;

    return AlertDialog(
      title: Text(
        esistente == null ? 'Nuovo salvadanaio' : 'Rinomina salvadanaio',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Nome',
              hintText: 'Es. Risparmio, Telefono…',
              errorText: _errore,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (_) {
              if (_errore != null) {
                setState(() => _errore = null);
              }
            },
            onSubmitted: (_) => _conferma(),
          ),
          const SizedBox(height: 8),
          Text('Colore', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: AppTheme.coloriSalvadanaio.map((valore) {
              final selezionato = _coloreSelezionato == valore;
              return GestureDetector(
                onTap: () {
                  setState(() => _coloreSelezionato = valore);
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Color(valore),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selezionato ? schema.onSurface : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: selezionato
                      ? const Icon(Icons.check, size: 18, color: Colors.white)
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: _conferma,
          child: Text(esistente == null ? 'Crea' : 'Salva'),
        ),
      ],
    );
  }
}
