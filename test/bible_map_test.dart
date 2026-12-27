import 'package:bible_app/pages/map_page.dart';
import 'package:bible_app/services/context_service.dart';
import 'package:bible_app/services/map_service.dart';
import 'package:bible_app/widgets/bible_map.dart';
import 'package:bible_app/widgets/chapter_places.dart';
import 'package:bible_app/widgets/context_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'context_fixtures.dart';
import 'map_fixtures.dart';

Future<void> openMapTab(WidgetTester tester, MapService service,
    {BookContext? data, double textScale = 1}) async {
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () => showContextSheet(context,
            data: data ?? genesis, chapter: 12, mapService: service),
        child: const Text('ouvrir'),
      ),
    ),
  ));
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Carte'));
  await tester.pumpAndSettle();
}

void main() {
  group('MapView', () {
    const size = Size(400, 300);

    test('montre tous les lieux situés', () {
      final view = MapView.fit([sichem, ai, egypte, nod], size);
      for (final p in [sichem, ai, egypte]) {
        expect((Offset.zero & size).contains(view.toScreen(p.place.position, size)),
            isTrue,
            reason: p.place.name);
      }
    });

    test('ne cache aucun lieu sous les boutons', () {
      final view = MapView.fit([sichem, ai, egypte], size, right: 60);
      for (final p in [sichem, ai, egypte]) {
        final at = view.toScreen(p.place.position, size);
        expect(at.dx, inInclusiveRange(0, 340), reason: p.place.name);
      }
    });

    test('un lieu seul n\'est pas grossi à l\'extrême', () {
      expect(MapView.fit([sichem], size).scale, lessThan(300));
    });

    test('le zoom garde l\'endroit visé sous le doigt', () {
      final view = MapView.fit([sichem, egypte], size);
      const focus = Offset(120, 80);
      final zoomed = view.zoomed(2, focus, size);
      expect(zoomed.scale, closeTo(view.scale * 2, 0.001));
      expect((zoomed.toMap(focus, size) - view.toMap(focus, size)).distance,
          lessThan(0.0001));
    });

    test('ne sort pas de la carte', () {
      final view = MapView.fit([sichem], size).moved(const Offset(1e6, 1e6));
      expect(view.center.dx, greaterThanOrEqualTo(-10));
      expect(view.center.dy, greaterThanOrEqualTo(-47));
    });
  });

  test('les versets qui se suivent sont regroupés', () {
    expect(chapterPlace(1, 'x', [4, 5, 6, 9]).versesLabel, 'v. 4–6, 9');
  });

  testWidgets('l\'onglet Carte liste les lieux et leur certitude',
      (tester) async {
    await openMapTab(tester, FakeMapService([sichem, ai, nod]));
    expect(find.byType(BibleMap), findsOneWidget);
    expect(find.text('v. 6'), findsOneWidget);
    await tester.drag(find.byType(MapLegend), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('v. 8 · emplacement discuté'), findsOneWidget);
    expect(find.text('v. 16 · emplacement inconnu'), findsOneWidget);
  });

  testWidgets('toucher l\'aperçu ouvre la carte en plein écran',
      (tester) async {
    await openMapTab(tester, FakeMapService([sichem, ai]));
    await tester.tap(find.bySemanticsLabel('Ouvrir la carte'));
    await tester.pumpAndSettle();
    expect(find.text('Carte – Genèse 12'), findsOneWidget);
    expect(find.byTooltip('Zoomer'), findsOneWidget);
  });

  testWidgets('sans lieu situé, pas de carte vide', (tester) async {
    await openMapTab(tester, FakeMapService([nod]));
    expect(find.byType(BibleMap), findsNothing);
    expect(find.text('Nod'), findsOneWidget);
  });

  testWidgets('sans aucun lieu, le dit', (tester) async {
    await openMapTab(tester, FakeMapService(const []));
    expect(find.text('Aucun lieu repéré dans ce chapitre.'), findsOneWidget);
  });

  testWidgets('une carte illisible ne casse pas le panneau', (tester) async {
    await openMapTab(tester, FakeMapService(const [], fails: true));
    expect(find.text("La carte n'a pas pu être chargée."), findsOneWidget);
    await tester.tap(find.text('Le livre'));
    await tester.pumpAndSettle();
    expect(find.text('Cadre historique'), findsOneWidget);
  });

  testWidgets('petit écran et grand texte : rien ne déborde', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openMapTab(tester, FakeMapService([sichem, ai, egypte]),
        textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.tap(find.bySemanticsLabel('Ouvrir la carte'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('plein écran', () {
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: MapPage(
          title: 'Carte – Genèse 12',
          base: emptyBase,
          places: [sichem, ai, egypte, nod],
        ),
      ));
      await tester.pumpAndSettle();
    }

    bool isSelected(WidgetTester tester, String name) => tester
        .widget<PlaceTile>(find.ancestor(
            of: find.text(name), matching: find.byType(PlaceTile)))
        .selected;

    testWidgets('toucher un repère le choisit dans la liste', (tester) async {
      await open(tester);
      final map = find.byType(BibleMap);
      final size = tester.getSize(map);
      final at = MapView.fit([sichem, ai, egypte], size, right: 60)
          .toScreen(egypte.place.position, size);
      await tester.tapAt(tester.getTopLeft(map) + at);
      await tester.pumpAndSettle();
      expect(isSelected(tester, 'Egypte'), isTrue);
      expect(isSelected(tester, 'Sichem'), isFalse);
    });

    testWidgets('toucher un nom dans la liste le choisit', (tester) async {
      await open(tester);
      await tester.tap(find.text('Sichem'));
      await tester.pumpAndSettle();
      expect(isSelected(tester, 'Sichem'), isTrue);
    });

    testWidgets('zoomer, déplacer et tout revoir', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Zoomer'));
      await tester.pump();
      await tester.drag(find.byType(BibleMap), const Offset(80, 40));
      await tester.pump();
      await tester.tap(find.byTooltip('Dézoomer'));
      await tester.tap(find.byTooltip('Tout voir'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('en paysage, la liste passe à côté', (tester) async {
      tester.view.physicalSize = const Size(720, 340);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester);
      expect(tester.getTopLeft(find.text('Sichem')).dx,
          greaterThan(tester.getSize(find.byType(BibleMap)).width));
      expect(tester.takeException(), isNull);
    });
  });
}
