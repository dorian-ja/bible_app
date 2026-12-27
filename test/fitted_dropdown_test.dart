import 'package:bible_app/widgets/fitted_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'context_fixtures.dart';

Widget dropdown({String? value, ValueChanged<String?>? onChanged}) =>
    MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Scaffold(
          body: SizedBox(
            // Place restante pour chaque liste sur un écran de 320 px.
            width: 116,
            child: FittedDropdown(
              value: value,
              items: const ['1', '10', '150'],
              label: (v) => 'Ch. $v',
              onChanged: onChanged ?? (_) {},
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('le choix reste lisible en grande police sur petit écran',
      (tester) async {
    await tester.pumpWidget(dropdown(value: '150'));
    expectTextNotCut(tester, find.text('Ch. 150'));
  });

  testWidgets('une valeur absente de la liste ne provoque pas d\'erreur',
      (tester) async {
    await tester.pumpWidget(dropdown(value: '151'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('choisir une ligne donne sa valeur', (tester) async {
    String? chosen;
    await tester.pumpWidget(
        dropdown(value: '1', onChanged: (v) => chosen = v));
    await tester.tap(find.text('Ch. 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ch. 10').last);
    await tester.pumpAndSettle();
    expect(chosen, '10');
  });
}
