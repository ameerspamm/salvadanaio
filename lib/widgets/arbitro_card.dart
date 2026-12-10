import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Scheda di accesso alla sezione "Arbitro" nella schermata principale.
class ArbitroCard extends StatelessWidget {
  const ArbitroCard({
    super.key,
    required this.numeroPartite,
    required this.daRicevere,
    required this.onTap,
  });

  final int numeroPartite;
  final double daRicevere;
  final VoidCallback onTap;

  static final NumberFormat _formato = NumberFormat.currency(
    locale: 'it_IT',
    symbol: '€',
  );

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    const colore = Color(0xFFEF6C00);

    final String sottotitolo;
    if (numeroPartite == 0) {
      sottotitolo = 'Segna le tue partite e i compensi';
    } else {
      final partite = numeroPartite == 1
          ? '1 partita'
          : '$numeroPartite partite';
      sottotitolo = daRicevere > 0
          ? '$partite · ${_formato.format(daRicevere)} da ricevere'
          : '$partite · tutti i compensi ricevuti';
    }

    return Material(
      color: schema.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            children: <Widget>[
              const CircleAvatar(
                backgroundColor: Color(0x33EF6C00),
                foregroundColor: colore,
                child: Icon(Icons.sports_soccer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Arbitro',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sottotitolo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 18, color: schema.outline),
            ],
          ),
        ),
      ),
    );
  }
}
