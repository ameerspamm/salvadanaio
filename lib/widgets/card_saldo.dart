import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

/// Scheda con il saldo e il riepilogo di entrate e uscite.
class CardSaldo extends StatelessWidget {
  const CardSaldo({
    super.key,
    required this.titolo,
    required this.saldo,
    required this.entrate,
    required this.uscite,
    required this.colori,
  });

  final String titolo;
  final double saldo;
  final double entrate;
  final double uscite;
  final List<Color> colori;

  static final NumberFormat _formato = NumberFormat.currency(
    locale: 'it_IT',
    symbol: '€',
  );

  @override
  Widget build(BuildContext context) {
    final testi = Theme.of(context).textTheme;
    final negativo = saldo < 0;
    final coloriSfondo = negativo
        ? const <Color>[Color(0xFF7F0000), AppTheme.uscita]
        : colori;

    return Container(
      key: const ValueKey<String>('card-saldo-sfondo'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: coloriSfondo,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            titolo,
            style: testi.titleSmall?.copyWith(
              color: Colors.white70,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formato.format(saldo),
              style: testi.displaySmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _Riepilogo(
                  etichetta: 'Entrate',
                  importo: entrate,
                  icona: Icons.south_east,
                  formato: _formato,
                ),
              ),
              Container(width: 1, height: 34, color: Colors.white24),
              Expanded(
                child: _Riepilogo(
                  etichetta: 'Uscite',
                  importo: uscite,
                  icona: Icons.north_east,
                  formato: _formato,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Riepilogo extends StatelessWidget {
  const _Riepilogo({
    required this.etichetta,
    required this.importo,
    required this.icona,
    required this.formato,
  });

  final String etichetta;
  final double importo;
  final IconData icona;
  final NumberFormat formato;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icona, color: Colors.white70, size: 18),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                etichetta,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formato.format(importo),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
