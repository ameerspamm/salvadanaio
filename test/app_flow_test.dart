import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:salvadanaio/main.dart';

void main() {
  testWidgets('apre un salvadanaio, aggiunge una entrata e la elimina',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const SalvadanaioApp());
    await tester.pumpAndSettle();

    // Crea il primo salvadanaio con il pulsante sempre visibile in basso.
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Risparmio');
    await tester.tap(find.text('Crea'));
    await tester.pumpAndSettle();
    expect(find.text('Risparmio'), findsOneWidget);

    // Dalla home si entra nel salvadanaio: qui ci sono saldo e movimenti.
    await tester.ensureVisible(find.text('Risparmio'));
    await tester.tap(find.text('Risparmio'));
    await tester.pumpAndSettle();
    expect(find.text('Saldo'), findsOneWidget);
    expect(find.text('Nessun movimento'), findsOneWidget);

    // Apre la schermata di inserimento dalla scheda del salvadanaio.
    await tester.tap(find.text('Entrata'));
    await tester.pumpAndSettle();
    expect(find.text('Nuova entrata'), findsOneWidget);

    // Inserisce importo e motivo, poi salva.
    await tester.enterText(find.byType(TextField).first, '12,50');
    await tester.tap(find.text('Paghetta'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Salva entrata'));
    await tester.tap(find.text('Salva entrata'));
    await tester.pumpAndSettle();

    // Tornati al dettaglio: il movimento è in lista e il saldo aggiornato.
    expect(find.text('Paghetta'), findsOneWidget);
    expect(find.textContaining('12,50'), findsWidgets);

    // Elimina il movimento tramite il cestino e conferma.
    await tester.tap(find.byTooltip('Elimina movimento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elimina'));
    await tester.pumpAndSettle();

    expect(find.text('Nessun movimento'), findsOneWidget);
  });
}
