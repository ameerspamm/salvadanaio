import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:salvadanaio/main.dart';

void main() {
  testWidgets('aggiunge una entrata e poi la elimina', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const SalvadanaioApp());
    await tester.pumpAndSettle();

    // Apre la schermata di inserimento.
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

    // Tornati alla home: il movimento è in lista e il saldo è aggiornato.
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
