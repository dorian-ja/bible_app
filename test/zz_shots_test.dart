import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bible_app/pages/map_page.dart';
import 'package:bible_app/services/context_service.dart';
import 'package:bible_app/services/map_service.dart';
import 'package:bible_app/widgets/context_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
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

  for (final (book, ch, b) in [
    ('Genèse', 12, Brightness.light),
    ('Actes', 27, Brightness.light),
    ('Josué', 15, Brightness.dark),
    ('Matthieu', 4, Brightness.light),
    ('Exode', 14, Brightness.light),
  ]) {
    testWidgets('carte $book $ch', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late MapBase base;
      late List<ChapterPlace> places;
      await tester.runAsync(() async {
        base = await service.loadBase();
        places = await service.placesOf(book, ch);
      });
      await tester.pumpWidget(app(
          MapPage(title: 'Carte – $book $ch', base: base, places: places, initial: places[1]),
          b: b));
      await tester.pumpAndSettle();
      await shot(tester, '${ch}_$book'.replaceAll(RegExp('[^A-Za-z0-9_]'), ''));
    });
  }

  testWidgets('panneau', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BookContext data;
    await tester.runAsync(() async {
      data = (await ContextService(bundle: DiskBundle()).load('Genèse'))!;
      await service.loadBase();
      await service.placesOf('Genèse', 12);
    });
    await tester.pumpWidget(app(Scaffold(body: Builder(
        builder: (c) => TextButton(
            onPressed: () => showContextSheet(c, data: data, chapter: 12, mapService: service),
            child: const Text('ouvrir'))))));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carte'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    await shot(tester, 'panneau');
  });
}
