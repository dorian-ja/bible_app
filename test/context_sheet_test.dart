import 'package:bible_app/services/context_service.dart';
import 'package:bible_app/widgets/context_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'context_fixtures.dart';

/// Ouvre le panneau comme le fait l'appli : par-dessus une page.
Future<void> openSheet(
  WidgetTester tester,
  BookContext data,
  int chapter, {
  int? verse,
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: ThemeData(brightness: brightness),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () =>
            showContextSheet(context, data: data, chapter: chapter, verse: verse),
        child: const Text('ouvrir'),
      ),
    ),
  ));
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('montre les notes du chapitre avec référence et type',
      (tester) async {
    await openSheet(tester, genesis, 10);
    expect(find.text('Genèse 10'), findsOneWidget);
    expect(find.text('Ce chapitre'), findsOneWidget);
    expect(find.text('v. 2–32'), findsOneWidget);
    expect(find.text('Époque'), findsOneWidget);
    expect(find.text('v. 4'), findsOneWidget);
    expect(find.text('Rhodes est une île.'), findsOneWidget);
    expect(find.text('Tarsis est loin.'), findsOneWidget);
    expect(find.text('La brique.'), findsNothing);
  });

  testWidgets('avec un verset, montre seulement ses notes', (tester) async {
    await openSheet(tester, genesis, 10, verse: 4);
    expect(find.text('Genèse 10:4'), findsOneWidget);
    expect(find.text('Ce verset'), findsOneWidget);
    expect(find.text('Rhodes est une île.'), findsOneWidget);
    expect(find.text('Les peuples.'), findsNothing);
    expect(find.text('Babylone.'), findsNothing);
  });

  testWidgets('un chapitre sans note le dit et garde le contexte du livre',
      (tester) async {
    await openSheet(tester, genesis, 3);
    expect(
        find.text("Pas de note de contexte pour ce chapitre. "
            "L'onglet « Le livre » donne le cadre général."),
        findsOneWidget);
    await tester.tap(find.text('Le livre'));
    await tester.pumpAndSettle();
    expect(find.text('Cadre historique'), findsOneWidget);
    expect(find.text('Le cadre du livre.'), findsOneWidget);
    expect(find.text('Peut-être inconnu.'), findsOneWidget);
    expect(find.textContaining('Pas de note'), findsNothing);
  });

  testWidgets('dans les Psaumes, on parle de psaume', (tester) async {
    await openSheet(tester, psalms, 127);
    expect(find.text('Psaume 127'), findsOneWidget);
    expect(find.text('Ce psaume'), findsOneWidget);
    expect(find.text('Psaumes 120 à 134'), findsOneWidget);
    expect(find.text('Les pèlerinages.'), findsOneWidget);
  });

  testWidgets('un psaume sans note le dit', (tester) async {
    await openSheet(tester, psalms, 1);
    expect(find.textContaining('Pas de note de contexte pour ce psaume.'),
        findsOneWidget);
  });

  testWidgets('les onglets restent lisibles en grande police', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openSheet(tester, genesis, 10, textScale: 2);
    expectTextNotCut(tester, find.text('Ce chapitre'));
  });

  testWidgets('les coins arrondis restent visibles en défilant',
      (tester) async {
    await openSheet(tester, genesis, 10);
    final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    expect(sheet.clipBehavior, Clip.antiAlias);
  });

  for (final brightness in Brightness.values) {
    for (final size in const [Size(320, 568), Size(568, 320)]) {
      testWidgets(
          'rien ne déborde : ${size.width.toInt()}×${size.height.toInt()}, '
          'texte ×2, ${brightness.name}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await openSheet(tester, genesis, 10,
            brightness: brightness, textScale: 2);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Le livre'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
