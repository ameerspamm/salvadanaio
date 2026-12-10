import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/salvadanaio.dart';
import '../theme/app_theme.dart';

/// Scheda di un salvadanaio nella lista della schermata principale.
class SalvadanaioCard extends StatelessWidget {
  const SalvadanaioCard({
    super.key,
    required this.salvadanaio,
    required this.saldo,
    required this.numeroMovimenti,
    required this.onTap,
  });

  final Salvadanaio salvadanaio;
  final double saldo;
  final int numeroMovimenti;
  final VoidCallback onTap;

  static final NumberFormat _formato = NumberFormat.currency(
    locale: 'it_IT',
    symbol: '€',
  );

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final colore = Color(salvadanaio.colore);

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
              CircleAvatar(
                backgroundColor: colore.withAlpha(40),
                foregroundColor: colore,
                child: const Icon(Icons.savings_outlined),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      salvadanaio.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      numeroMovimenti == 1
                          ? '1 movimento'
                          : '$numeroMovimenti movimenti',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        _formato.format(saldo),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: saldo < 0 ? AppTheme.uscita : schema.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: schema.outline,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
