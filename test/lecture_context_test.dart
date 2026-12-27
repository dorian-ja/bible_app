import 'dart:async';

import 'package:bible_app/services/context_service.dart';
import 'package:bible_app/widgets/context_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'context_fixtures.dart';

/// Service dont chaque réponse est donnée à la main, pour choisir l'ordre.
class ManualService extends ContextService {
  final Map<String, Completer<BookContext?>> answers = {};

  @override
  Future<BookContext?> load(String book) =>
      (answers[book] ??= Completer()).future;
}

Widget page(String? book, int? chapter, ContextService service,
        {ValueChanged<BookContext?>? onLoaded}) =>
    MaterialApp(
      home: Scaffold(
        body: ContextButton(
          book: book,
          chapter: chapter,
          service: service,
          onLoaded: onLoaded,
        ),
      ),
    );

void main() {
  late ManualService service;
  final button = find.byTooltip('Contexte historique et géographique');

  setUp(() => service = ManualService());

  testWidgets('visible pour un livre qui a un contexte', (tester) async {
    await tester.pumpWidget(page('Genèse', 10, service));
    expect(button, findsNothing);
    service.answers['Genèse']!.complete(genesis);
    await tester.pump();
    expect(button, findsOneWidget);
  });

  testWidgets('absent pour un livre sans contexte', (tester) async {
    await tester.pumpWidget(page('Exode', 1, service));
    service.answers['Exode']!.complete(null);
    await tester.pump();
    expect(button, findsNothing);
  });

  testWidgets('absent, sans erreur, si la lecture échoue', (tester) async {
    await tester.pumpWidget(page('Genèse', 1, service));
    service.answers['Genèse']!.completeError(Exception('illisible'));
    await tester.pump();
    expect(button, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('une lecture ratée est retentée au chapitre suivant',
      (tester) async {
    await tester.pumpWidget(page('Genèse', 10, service));
    service.answers.remove('Genèse')!.completeError(Exception('réseau'));
    await tester.pump();
    await tester.pumpWidget(page('Genèse', 11, service));
    service.answers['Genèse']?.complete(genesis);
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);
  });

  testWidgets('une réponse tardive pour l\'ancien livre est ignorée',
      (tester) async {
    await tester.pumpWidget(page('Genèse', 10, service));
    await tester.pumpWidget(page('Psaume', 127, service));
    service.answers['Psaume']!.complete(psalms);
    await tester.pump();
    service.answers['Genèse']!.complete(genesis);
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Psaume 127'), findsOneWidget);
    expect(find.text('Les pèlerinages.'), findsOneWidget);
  });

  testWidgets('ne signale à la page que le livre affiché', (tester) async {
    final loaded = <String?>[];
    void onLoaded(BookContext? data) => loaded.add(data?.book);
    await tester.pumpWidget(page('Genèse', 10, service, onLoaded: onLoaded));
    await tester.pumpWidget(page('Psaume', 127, service, onLoaded: onLoaded));
    service.answers['Genèse']!.complete(genesis);
    service.answers['Psaume']!.complete(psalms);
    await tester.pump();
    expect(loaded, ['Psaume']);
  });

  testWidgets('disparaît dès que l\'on passe à un livre sans contexte',
      (tester) async {
    await tester.pumpWidget(page('Genèse', 10, service));
    service.answers['Genèse']!.complete(genesis);
    await tester.pump();
    await tester.pumpWidget(page('Exode', 1, service));
    expect(button, findsNothing);
  });

  testWidgets('ouvre le panneau sur le chapitre affiché', (tester) async {
    await tester.pumpWidget(page('Genèse', 10, service));
    service.answers['Genèse']!.complete(genesis);
    await tester.pump();
    await tester.pumpWidget(page('Genèse', 11, service));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Genèse 11'), findsOneWidget);
    expect(find.text('La brique.'), findsOneWidget);
  });
}
