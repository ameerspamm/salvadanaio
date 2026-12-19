import 'dart:convert';

import 'package:compleanni/main.dart';
import 'package:compleanni/services/birthday_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mostra lo stato vuoto quando non ci sono compleanni',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferenze = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      CompleanniApp(repository: BirthdayRepository(preferenze)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nessun compleanno ancora'), findsOneWidget);
    expect(find.text('Aggiungi il primo compleanno'), findsOneWidget);
    expect(find.text('Inizia da qui'), findsOneWidget);
  });

  testWidgets('mostra un compleanno salvato', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'compleanni.v1': jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'anna',
          'nome': 'Anna',
          'giorno': 20,
          'mese': 12,
          'anno': 1990,
          'eventId': 'evento-1',
        },
      ]),
    });
    final preferenze = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      CompleanniApp(repository: BirthdayRepository(preferenze)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Anna'), findsWidgets);
    expect(find.text('Prossimi compleanni'), findsOneWidget);
    expect(find.text('Nessun compleanno ancora'), findsNothing);
  });
}
