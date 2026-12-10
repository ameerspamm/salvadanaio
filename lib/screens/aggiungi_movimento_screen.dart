import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/movimento.dart';
import '../theme/app_theme.dart';

/// Schermata di inserimento di una nuova entrata o uscita.
class AggiungiMovimentoScreen extends StatefulWidget {
  const AggiungiMovimentoScreen({
    super.key,
    required this.entrata,
    required this.salvadanaioId,
    required this.nomeSalvadanaio,
  });

  final bool entrata;
  final String salvadanaioId;
  final String nomeSalvadanaio;

  @override
  State<AggiungiMovimentoScreen> createState() =>
      _AggiungiMovimentoScreenState();
}

class _AggiungiMovimentoScreenState extends State<AggiungiMovimentoScreen> {
  static const List<String> _suggerimentiMotivo = <String>[
    'Paghetta',
    'Stipendio',
    'Regalo',
    'Spesa',
    'Partita',
    'Altro',
  ];

  final TextEditingController _importoController = TextEditingController();
  final TextEditingController _motivoController = TextEditingController();
  final DateFormat _formatoData = DateFormat('dd/MM/yyyy');

  String? _motivoSelezionato;
  DateTime _data = DateTime.now();

  bool get _entrata => widget.entrata;

  Color get _colore => _entrata ? AppTheme.entrata : AppTheme.uscita;

  @override
  void dispose() {
    _importoController.dispose();
    _motivoController.dispose();
    super.dispose();
  }

  double? _importo() {
    final testo = _importoController.text.trim().replaceAll(',', '.');
    final valore = double.tryParse(testo);
    if (valore == null || valore <= 0) {
      return null;
    }
    return double.parse(valore.toStringAsFixed(2));
  }

  Future<void> _scegliData() async {
    final scelta = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Scegli la data del movimento',
    );
    if (scelta != null) {
      setState(() => _data = scelta);
    }
  }

  void _salva() {
    final importo = _importo();
    if (importo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Inserisci un importo valido, maggiore di zero.'),
        ),
      );
      return;
    }

    final motivoScritto = _motivoController.text.trim();
    final motivo = motivoScritto.isNotEmpty
        ? motivoScritto
        : (_motivoSelezionato ?? (_entrata ? 'Entrata' : 'Uscita'));

    Navigator.of(context).pop(
      Movimento(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        importo: importo,
        motivo: motivo,
        data: _data,
        isEntrata: _entrata,
        salvadanaioId: widget.salvadanaioId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final testi = Theme.of(context).textTheme;
    final indentaturaBordo = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_entrata ? 'Nuova entrata' : 'Nuova uscita'),
        backgroundColor: _colore,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.savings_outlined,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Salvadanaio: ${widget.nomeSalvadanaio}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: testi.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _importoController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w700,
                color: _colore,
              ),
              decoration: InputDecoration(
                labelText: 'Importo',
                prefixText: '€ ',
                prefixStyle: TextStyle(
                  fontSize: 30,
                  color: _colore,
                  fontWeight: FontWeight.w600,
                ),
                border: indentaturaBordo,
              ),
              onSubmitted: (_) => _salva(),
            ),
            const SizedBox(height: 24),
            Text('Motivo', style: testi.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _suggerimentiMotivo.map((motivo) {
                final selezionato = _motivoSelezionato == motivo;
                return ChoiceChip(
                  label: Text(motivo),
                  selected: selezionato,
                  onSelected: (_) {
                    setState(
                      () => _motivoSelezionato = selezionato ? null : motivo,
                    );
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _motivoController,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: 'Scrivi un motivo (facoltativo)',
                hintText: 'Es. Paghetta settimanale',
                helperText: 'Se scrivi un motivo, ha la precedenza sul chip.',
                border: indentaturaBordo,
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Data'),
              subtitle: Text(_formatoData.format(_data)),
              trailing: TextButton(
                onPressed: _scegliData,
                child: const Text('Cambia'),
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                onPressed: _salva,
                style: FilledButton.styleFrom(
                  backgroundColor: _colore,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: Icon(_entrata ? Icons.add : Icons.remove),
                label: Text(_entrata ? 'Salva entrata' : 'Salva uscita'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
