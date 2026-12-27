import 'dart:async';

import 'package:bible_app/database/database.dart';
import 'package:bible_app/pages/lecture_page.dart';
import 'package:bible_app/services/database_service.dart';
import 'package:drift/drift.dart' hide isNull, Column;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tient le rôle de l'accueil : garde la demande jusqu'à ce qu'elle soit suivie.
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => HomeState();
}

class HomeState extends State<Home> {
  (String, String, int?)? request;
  String title = '';

  void ask(String book, String chapter, [int? verse]) =>
      setState(() => request = (book, chapter, verse));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: LecturePage(
          initialBook: request?.$1,
          initialChapter: request?.$2,
          initialVerse: request?.$3,
          onRedirectionConsumed: () => setState(() => request = null),
          onTitleChange: (t) => setState(() => title = t),
        ),
      );
}

void main() {
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('flutter_tts'),
            (call) async => call.method == 'getVoices' ? <Object?>[] : 1);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    DatabaseService.db = db;
    await db.batch((b) => b.insertAll(db.verses, [
          for (var chapter = 1; chapter <= 5; chapter++)
            for (var verse = 1; verse <= 60; verse++)
              VersesCompanion.insert(
                book: 'Genèse',
                chapter: chapter,
                verse: verse,
                textContent: 'Texte $chapter.$verse',
              ),
        ]));
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  /// Les polices se téléchargent : leur absence ne doit pas compter ici.
  Future<void> withoutFonts(Future<void> Function() body) async {
    (Object, StackTrace)? failure;
    await runZonedGuarded(() async {
      try {
        await body();
      } catch (e, s) {
        failure = (e, s);
      }
    }, (e, s) {
      if (!'$e'.contains('Failed to load font')) failure ??= (e, s);
    });
    if (failure case (final e, final s)) Error.throwWithStackTrace(e, s);
  }

  testWidgets('verset du chapitre déjà affiché : on y va, puis on reste libre',
      (tester) => withoutFonts(() async {
    await tester.pumpWidget(const MaterialApp(home: Home()));
    await settle(tester);
    final home = tester.state<HomeState>(find.byType(Home));
    home.ask('Genèse', '4', 1);
    await settle(tester);
    expect(home.title, 'Genèse 4');
    expect(home.request, isNull);

    Finder verse(int n) => find.textContaining('Texte 4.$n', findRichText: true);
    expect(verse(50).hitTestable(), findsNothing);
    home.ask('Genèse', '4', 50);
    await settle(tester);
    expect(home.request, isNull, reason: 'la demande est suivie');
    expect(verse(50).hitTestable(), findsWidgets);

    // Un simple rafraîchissement de l'accueil ne ramène pas en arrière.
    home.ask('Genèse', '5');
    await settle(tester);
    expect(home.title, 'Genèse 5');

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
    await tester.pump(const Duration(seconds: 5));
  }));
}
