import 'dart:convert';
import 'dart:io';

import 'package:bible_app/pages/people_page.dart';
import 'package:bible_app/services/people_service.dart';
import 'package:bible_app/widgets/people_circle.dart';
import 'package:bible_app/widgets/people_cloud.dart';
import 'package:bible_app/widgets/person_details.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePeopleService implements PeopleService {
  FakePeopleService(this.graph);

  final PeopleGraph? graph;
  int calls = 0;

  @override
  Future<PeopleGraph> load() {
    calls++;
    return graph == null
        ? Future.error(Exception('illisible'))
        : SynchronousFuture(graph!);
  }
}

void main() {
  final graph = PeopleGraph.fromJson(
      jsonDecode(File('assets/people/people.json').readAsStringSync())
          as Map<String, dynamic>);
  final read = <Passage>[];
  setUp(read.clear);

  Future<FakePeopleService> open(WidgetTester tester,
      {Size size = const Size(400, 800),
      double textScale = 1,
      Brightness brightness = Brightness.light,
      PeopleGraph? data,
      PeopleTrail? trail,
      bool fails = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = FakePeopleService(fails ? null : data ?? graph);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                PeoplePage(
                    onPassage: read.add, service: service, trail: trail),
          )),
          child: const Text('accueil'),
        ),
      ),
    ));
    await tester.tap(find.text('accueil'));
    await tester.pumpAndSettle();
    return service;
  }

  Future<void> search(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip('Chercher un personnage'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), name);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, name).first);
    await tester.pumpAndSettle();
  }

  Person shown(WidgetTester tester) =>
      tester.widget<PersonDetails>(find.byType(PersonDetails)).person;

  testWidgets('toucher un point ouvre sa fiche, entourée de ses proches',
      (tester) async {
    await open(tester);
    final cloud = find.byType(PeopleCloud);
    final size = tester.getSize(cloud);
    final adam = graph.majors.firstWhere((p) => p.name == 'Adam');
    await tester.tapAt(
        tester.getTopLeft(cloud) + adam.position! * (size.width / graph.width));
    await tester.pumpAndSettle();
    expect(shown(tester), adam);
    expect(find.byType(PeopleCircle), findsOneWidget);
    expect(find.byType(PeopleCloud), findsNothing);
  });

  testWidgets('toucher un nom ouvre ce personnage, pas son voisin',
      (tester) async {
    await open(tester);
    final cloud = find.byType(PeopleCloud);
    final scale = tester.getSize(cloud).width / graph.width;
    final cham = graph.majors.firstWhere((p) => p.name == 'Cham');
    // Le nom est écrit juste sous le point.
    await tester.tapAt(tester.getTopLeft(cloud) +
        cham.position! * scale +
        const Offset(0, 17));
    await tester.pumpAndSettle();
    expect(shown(tester), cham);
  });

  testWidgets('au retour, le nuage est là où on l\'avait laissé',
      (tester) async {
    await open(tester);
    CloudView? view() =>
        tester.widget<PeopleCloud>(find.byType(PeopleCloud)).initialView;
    expect(view(), isNull);
    await tester.drag(find.byType(PeopleCloud), const Offset(0, -500));
    await tester.pumpAndSettle();
    await search(tester, 'Ruth');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(view()!.origin.dy, greaterThan(500));
  });

  testWidgets('après un verset, la page reprend au même personnage',
      (tester) async {
    final trail = PeopleTrail();
    await open(tester, trail: trail);
    await search(tester, 'Goliath');
    tester.state<NavigatorState>(find.byType(Navigator)).popUntil(
        (route) => route.isFirst);
    await tester.pumpAndSettle();
    await tester.tap(find.text('accueil'));
    await tester.pumpAndSettle();
    expect(shown(tester).name, 'Goliath');
  });

  testWidgets('recherche vide : les principaux, dans l\'ordre',
      (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Chercher un personnage'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Adam'), findsOneWidget);
  });

  testWidgets('un personnage très cité : ses versets par livre',
      (tester) async {
    await open(tester);
    await search(tester, 'Jésus');
    final scroll = find.descendant(
        of: find.byType(PersonDetails), matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(
        find.widgetWithText(ExpansionTile, 'Matthieu'), 300,
        scrollable: scroll.first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ExpansionTile, 'Matthieu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ExpansionTile, 'Matthieu'));
    await tester.pumpAndSettle();
    expect(find.text('Matthieu 1:1'), findsOneWidget);
  });

  testWidgets('chercher, passer à un proche, puis revenir', (tester) async {
    await open(tester);
    await search(tester, 'Ruth');
    expect(shown(tester).name, 'Ruth');
    await tester.tap(find.descendant(
        of: find.byType(PeopleCircle), matching: find.text('Boaz')));
    await tester.pumpAndSettle();
    expect(shown(tester).name, 'Boaz');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(shown(tester).name, 'Ruth');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(PeopleCloud), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('accueil'), findsOneWidget);
  });

  testWidgets('revenir au nuage d\'un seul geste', (tester) async {
    await open(tester);
    await search(tester, 'Ruth');
    await tester.tap(find.byTooltip('Revenir au nuage'));
    await tester.pumpAndSettle();
    expect(find.byType(PeopleCloud), findsOneWidget);
  });

  testWidgets('pas plus de douze proches autour, le reste est annoncé',
      (tester) async {
    await open(tester);
    await search(tester, 'David');
    final circle = tester.widget<PeopleCircle>(find.byType(PeopleCircle));
    expect(circle.ties.length, greaterThan(12));
    expect(find.text('${circle.ties.length - 12} autres liens dans la fiche'),
        findsOneWidget);
  });

  testWidgets('deux proches du même nom se distinguent', (tester) async {
    await open(tester);
    await search(tester, 'Bath-Schéba');
    for (final label in [
      'Nathan, fils',
      'Nathan, prophète qui défend Salomon avec elle',
    ]) {
      expect(
          find.descendant(
              of: find.byType(PeopleCircle), matching: find.text(label)),
          findsOneWidget,
          reason: label);
    }
  });

  testWidgets('masquer un type de lien le retire autour du personnage',
      (tester) async {
    await open(tester);
    await search(tester, 'Goliath');
    Finder around(String name) => find.descendant(
        of: find.byType(PeopleCircle), matching: find.text(name));
    expect(around('David'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(FilterChip, 'Conflit'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Conflit'));
    await tester.pumpAndSettle();
    expect(around('David'), findsNothing);
    // La fiche garde la liste complète.
    await tester.scrollUntilVisible(
        find.descendant(
            of: find.byType(PersonDetails), matching: find.text('David')),
        80,
        scrollable: find.descendant(
            of: find.byType(PersonDetails), matching: find.byType(Scrollable)));
  });

  testWidgets('un verset touché ouvre la lecture', (tester) async {
    await open(tester);
    await search(tester, 'Goliath');
    await tester.scrollUntilVisible(find.text('1 Samuel 17:49–51'), 80,
        scrollable: find.descendant(
            of: find.byType(PersonDetails), matching: find.byType(Scrollable)));
    await tester.ensureVisible(find.text('1 Samuel 17:49–51'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 Samuel 17:49–51'));
    await tester.pumpAndSettle();
    expect(read.single.label, '1 Samuel 17:49–51');
    expect(find.text('accueil'), findsOneWidget);
  });

  testWidgets('un personnage peu cité a aussi sa fiche', (tester) async {
    await open(tester);
    await search(tester, 'Orpa');
    expect(shown(tester).isMajor, isFalse);
    expect(find.textContaining('Nommé dans'), findsOneWidget);
  });

  testWidgets('recherche sans résultat', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Chercher un personnage'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Aucun personnage trouvé.'), findsOneWidget);
  });

  testWidgets('données illisibles : on peut réessayer', (tester) async {
    final service = await open(tester, fails: true);
    expect(find.text("Les personnages n'ont pas pu être chargés."),
        findsOneWidget);
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(service.calls, 2);
  });

  testWidgets('zoomer et se déplacer dans le nuage', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Zoomer'));
    await tester.pump();
    await tester.drag(find.byType(PeopleCloud), const Offset(-60, -400));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byTooltip('Dézoomer'));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  });

  for (final (name, size, scale) in [
    ('petit écran, grand texte', const Size(320, 560), 2.0),
    ('paysage', const Size(720, 340), 1.0),
  ]) {
    testWidgets('$name : rien ne déborde', (tester) async {
      await open(tester,
          size: size, textScale: scale, brightness: Brightness.dark);
      expect(tester.takeException(), isNull);
      await search(tester, 'David');
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(PersonDetails), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
