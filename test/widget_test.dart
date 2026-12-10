import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:salvadanaio/main.dart';

void main() {
  testWidgets('la home mostra solo l\'elenco dei salvadanai e l\'arbitro',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const SalvadanaioApp());
    await tester.pumpAndSettle();

    expect(find.text('I miei salvadanai'), findsOneWidget);
    expect(find.text('Nessun salvadanaio'), findsOneWidget);
    expect(find.text('Crea salvadanaio'), findsOneWidget);
    expect(find.text('Arbitro'), findsOneWidget);

    // Nessun totale complessivo di tutti i salvadanai in home.
    expect(find.text('Saldo totale'), findsNothing);
    expect(find.text('Entrata'), findsNothing);
    expect(find.text('Uscita'), findsNothing);
  });
}
