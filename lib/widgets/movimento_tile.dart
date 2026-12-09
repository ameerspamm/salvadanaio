import 'package:flutter/material.dart';

import '../models/movimento.dart';
import '../theme/app_theme.dart';

/// Riga della lista dei movimenti: verde per le entrate, rossa per le uscite.
class MovimentoTile extends StatelessWidget {
  const MovimentoTile({
    super.key,
    required this.movimento,
    required this.importoFormattato,
    required this.dataFormattata,
    required this.onElimina,
  });

  final Movimento movimento;
  final String importoFormattato;
  final String dataFormattata;
  final VoidCallback onElimina;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final colore = movimento.isEntrata ? AppTheme.entrata : AppTheme.uscita;
    final segno = movimento.isEntrata ? '+' : '−';

    return Material(
      color: schema.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: colore.withAlpha(40),
          foregroundColor: colore,
          child: Icon(
            movimento.isEntrata ? Icons.arrow_downward : Icons.arrow_upward,
          ),
        ),
        title: Text(
          movimento.motivo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(dataFormattata),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '$segno$importoFormattato',
                  style: TextStyle(
                    color: colore,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: onElimina,
              tooltip: 'Elimina movimento',
              icon: Icon(Icons.delete_outline, color: schema.outline),
            ),
          ],
        ),
      ),
    );
  }
}
