import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:salvadanaio/main.dart';

void main() {
  testWidgets('registra, segna come ricevuta ed elimina una partita',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const SalvadanaioApp());
    await tester.pumpAndSettle();

    // Apre la sezione Arbitro dalla scheda in home.
    await tester.tap(find.text('Arbitro'));
    await tester.pumpAndSettle();
    expect(find.text('Compensi arbitro'), findsOneWidget);
    expect(find.text('Nessuna partita'), findsOneWidget);

    // Crea una partita con compenso.
    await tester.tap(find.text('Nuova partita'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).at(0),
      'Campionato U17 – Team A vs Team B',
    );
    await tester.enterText(find.byType(TextField).at(1), '30');
    await tester.tap(find.text('Aggiungi'));
    await tester.pumpAndSettle();

    // La partita compare in lista come "Da ricevere".
    expect(find.text('Campionato U17 – Team A vs Team B'), findsOneWidget);
    expect(find.textContaining('30,00'), findsWidgets);
    expect(find.textContaining('Da ricevere'), findsWidgets);

    // Segna il compenso come ricevuto.
    await tester.tap(find.byTooltip('Segna come ricevuta'));
    await tester.pumpAndSettle();

    expect(find.text('Compenso segnato come ricevuto'), findsOneWidget);
    expect(find.textContaining('30,00'), findsWidgets);
    expect(find.textContaining('Ricevuta'), findsWidgets);

    // Si può eliminare una partita aggiunta per sbaglio dal dialogo di modifica.
    await tester.tap(find.text('Campionato U17 – Team A vs Team B'));
    await tester.pumpAndSettle();
    expect(find.text('Modifica partita'), findsOneWidget);

    await tester.tap(find.text('Elimina'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Elimina'));
    await tester.pumpAndSettle();

    expect(find.text('Nessuna partita'), findsOneWidget);
  });
}
