import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salvadanaio/widgets/card_saldo.dart';

void main() {
  testWidgets('con saldo negativo la scheda ha lo sfondo rosso', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CardSaldo(
            titolo: 'Saldo',
            saldo: -10,
            entrate: 0,
            uscite: 10,
            colori: <Color>[Colors.green, Colors.teal],
          ),
        ),
      ),
    );

    final container = tester.widget<Container>(
      find.byKey(const ValueKey<String>('card-saldo-sfondo')),
    );
    final gradient =
        (container.decoration! as BoxDecoration).gradient! as LinearGradient;

    expect(gradient.colors, <Color>[const Color(0xFF7F0000), const Color(0xFFC62828)]);
  });

  testWidgets('con saldo positivo mantiene i colori passati', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CardSaldo(
            titolo: 'Saldo',
            saldo: 10,
            entrate: 10,
            uscite: 0,
            colori: <Color>[Colors.green, Colors.teal],
          ),
        ),
      ),
    );

    final container = tester.widget<Container>(
      find.byKey(const ValueKey<String>('card-saldo-sfondo')),
    );
    final gradient =
        (container.decoration! as BoxDecoration).gradient! as LinearGradient;

    expect(gradient.colors, <Color>[Colors.green, Colors.teal]);
  });
}
