import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bible_app/pages/map_page.dart';
import 'package:bible_app/pages/people_page.dart';
import 'package:bible_app/services/people_service.dart';
import 'package:bible_app/services/context_service.dart';
import 'package:bible_app/services/map_service.dart';
import 'package:bible_app/widgets/context_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';


class DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

class Ready implements MapService {
  Ready(this.b, this.p);
  final MapBase b;
  final List<ChapterPlace> p;
  @override
  Future<MapBase> loadBase() => SynchronousFuture(b);
  @override
  Future<List<ChapterPlace>> placesOf(String book, int chapter) => SynchronousFuture(p);
}

final key = GlobalKey();
Future<void> shot(WidgetTester tester, String name) async {
  final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final img = await b.toImage(pixelRatio: 1.5);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final s = base64Encode(png!.buffer.asUint8List());
    for (var i = 0; i < s.length; i += 4000) {
      // ignore: avoid_print
      print('SHOT|$name|${s.substring(i, i + 4000 > s.length ? s.length : i + 4000)}|');
    }
  });
}

Widget app(Widget home, {Brightness b = Brightness.light}) => RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          fontFamily: 'Roboto',
          scaffoldBackgroundColor: b == Brightness.light ? const Color(0xFFFFF8F0) : null,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4E342E), brightness: b)),
      home: home,
    ));

class ReadyPeople implements PeopleService {
  ReadyPeople(this.g);
  final PeopleGraph g;
  @override
  Future<PeopleGraph> load() => SynchronousFuture(g);
}

void main() {
  final service = MapService(bundle: DiskBundle());
  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT']!;
    final dir = '$root/bin/cache/artifacts/material_fonts';
    Future<ByteData> f(String n) async => ByteData.sublistView(File('$dir/$n').readAsBytesSync());
    await (FontLoader('Roboto')
          ..addFont(f('Roboto-Regular.ttf'))
          ..addFont(f('Roboto-Bold.ttf'))
          ..addFont(f('Roboto-Italic.ttf')))
        .load();
    await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
  });

  final graph = PeopleGraph.fromJson(jsonDecode(File('assets/people/people.json').readAsStringSync()) as Map<String, dynamic>);
  for (final (name, who, b, dy) in [
    ('a1_nuage', null, Brightness.light, 0.0),
    ('a2_nuage', null, Brightness.light, -700.0),
    ('a3_nuage', null, Brightness.dark, -1500.0),
    ('b1_david', 'David', Brightness.light, 0.0),
    ('b2_jesus', 'Jésus', Brightness.light, 0.0),
    ('b3_ruth', 'Ruth', Brightness.dark, 0.0),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(PeoplePage(onPassage: (_) {}, service: ReadyPeople(graph)), b: b));
      await tester.pumpAndSettle();
      if (dy != 0) await tester.dragFrom(const Offset(200, 750), Offset(0, dy));
      if (who != null) {
        await tester.tap(find.byTooltip('Chercher un personnage'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), who);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, who).first);
      }
      await tester.pumpAndSettle();
      await shot(tester, name);
    });
  }
}
