import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:salvadanaio/main.dart';

void main() {
  testWidgets('la schermata principale mostra saldo, pulsanti e arbitro',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const SalvadanaioApp());
    await tester.pumpAndSettle();

    expect(find.text('Saldo totale'), findsOneWidget);
    expect(find.text('Entrata'), findsOneWidget);
    expect(find.text('Uscita'), findsOneWidget);
    expect(find.text('Arbitro'), findsOneWidget);
    expect(find.text('Nessun salvadanaio'), findsOneWidget);
    expect(find.text('Crea salvadanaio'), findsOneWidget);
  });
}
