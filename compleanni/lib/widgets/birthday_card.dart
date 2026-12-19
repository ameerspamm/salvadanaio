import 'package:flutter/material.dart';

import '../models/compleanno.dart';

/// Scheda di un compleanno nella lista della home.
class BirthdayCard extends StatelessWidget {
  const BirthdayCard({
    super.key,
    required this.compleanno,
    required this.adesso,
    required this.onTap,
    required this.onElimina,
  });

  final Compleanno compleanno;
  final DateTime adesso;
  final VoidCallback onTap;
  final VoidCallback onElimina;

  static const List<Color> _coloriMese = <Color>[
    Color(0xFF8C6BC8),
    Color(0xFFD45D8C),
    Color(0xFF3E9B72),
    Color(0xFFE58A3A),
    Color(0xFF4C9A56),
    Color(0xFFE0A43B),
    Color(0xFFD96B43),
    Color(0xFFC85656),
    Color(0xFF8F6B45),
    Color(0xFFB36B35),
    Color(0xFF6B6F9C),
    Color(0xFFC44E68),
  ];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final schema = tema.colorScheme;
    final accento = _coloriMese[(compleanno.mese - 1) % _coloriMese.length];
    final giorni = compleanno.giorniAlProssimo(adesso);
    final eta = compleanno.etaCheCompie(adesso);
    final sottotitolo = eta == null
        ? compleanno.dataEstesa
        : '${compleanno.dataEstesa} · compie $eta anni';

    return Material(
      color: schema.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: schema.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            children: <Widget>[
              Container(
                width: 58,
                height: 66,
                decoration: BoxDecoration(
                  color: accento.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      '${compleanno.giorno}',
                      style: TextStyle(
                        color: accento,
                        fontSize: 24,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      compleanno.meseBreve,
                      style: TextStyle(
                        color: accento,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      compleanno.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sottotitolo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: schema.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: <Widget>[
                        _Etichetta(
                          icona: Icons.cake_outlined,
                          testo: _testoGiorni(giorni),
                          evidenziata: giorni <= 1,
                        ),
                        if (compleanno.nelCalendario) ...<Widget>[
                          const SizedBox(width: 8),
                          _Etichetta(
                            icona: Icons.event_repeat,
                            testo: 'Ogni anno',
                            colore: schema.tertiary,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opzioni',
                icon: Icon(
                  Icons.more_vert,
                  color: schema.onSurfaceVariant,
                ),
                onSelected: (valore) {
                  if (valore == 'elimina') {
                    onElimina();
                  }
                },
                itemBuilder: (context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'elimina',
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.delete_outline),
                        SizedBox(width: 12),
                        Text('Elimina'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _testoGiorni(int giorni) {
    if (giorni == 0) {
      return 'Oggi';
    }
    if (giorni == 1) {
      return 'Domani';
    }
    if (giorni < 7) {
      return 'Tra $giorni giorni';
    }
    if (giorni < 14) {
      return 'Tra una settimana';
    }
    return 'Tra $giorni giorni';
  }
}

class _Etichetta extends StatelessWidget {
  const _Etichetta({
    required this.icona,
    required this.testo,
    this.evidenziata = false,
    this.colore,
  });

  final IconData icona;
  final String testo;
  final bool evidenziata;
  final Color? colore;

  @override
  Widget build(BuildContext context) {
    final schema = Theme.of(context).colorScheme;
    final coloreFinale =
        colore ?? (evidenziata ? schema.primary : schema.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: coloreFinale.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icona, size: 12, color: coloreFinale),
          const SizedBox(width: 4),
          Text(
            testo,
            style: TextStyle(
              color: coloreFinale,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
