import 'dart:convert';

import 'package:bible_app/services/context_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Paquet de fichiers en mémoire, qui note chaque lecture.
class FakeBundle extends AssetBundle {
  FakeBundle(this.files);

  final Map<String, Object> files;
  final List<String> reads = [];

  @override
  Future<ByteData> load(String key) async {
    reads.add(key);
    final data = files[key];
    if (data == null) throw FlutterError('Fichier absent : $key');
    return ByteData.sublistView(utf8.encode(jsonEncode(data)));
  }

  @override
  Future<T> loadStructuredData<T>(
          String key, Future<T> Function(String value) parser) async =>
      parser(await loadString(key));
}

Map<String, Object> note(int c, int v, int c2, int v2, [String text = 'x.']) =>
    {'c': c, 'v': v, 'c2': c2, 'v2': v2, 'type': 'Lieu', 'text': [text]};

FakeBundle bundle(String book, List<Map<String, Object>> notes) => FakeBundle({
      'assets/context/index.json': {book: '01'},
      'assets/context/01.json': {
        'book': book,
        'intro': [
          {
            'title': 'Auteur',
            'text': ['Inconnu.']
          }
        ],
        'notes': notes,
      },
    });

Future<BookContext> loadBook(
        String book, List<Map<String, Object>> notes) async =>
    (await ContextService(bundle: bundle(book, notes)).load(book))!;

void main() {
  test('un livre sans contexte renvoie null', () async {
    final service = ContextService(bundle: bundle('Genèse', []));
    expect(await service.load('Exode'), isNull);
  });

  test('un livre n\'est lu qu\'une fois', () async {
    final files = bundle('Genèse', [note(1, 1, 1, 1)]);
    final service = ContextService(bundle: files);
    await Future.wait([service.load('Genèse'), service.load('Genèse')]);
    await service.load('Genèse');
    expect(files.reads.where((k) => k.endsWith('01.json')), hasLength(1));
  });

  test('une lecture ratée peut être retentée', () async {
    final files = bundle('Genèse', [note(1, 1, 1, 1)]);
    final saved = files.files.remove('assets/context/01.json')!;
    final service = ContextService(bundle: files);
    await expectLater(service.load('Genèse'), throwsA(isA<FlutterError>()));
    files.files['assets/context/01.json'] = saved;
    expect((await service.load('Genèse'))!.notes, hasLength(1));
  });

  test('l\'introduction du livre est lue', () async {
    final data = await loadBook('Genèse', []);
    expect(data.intro.single.title, 'Auteur');
    expect(data.intro.single.text, ['Inconnu.']);
  });

  test('une note sur plusieurs psaumes concerne chacun d\'eux', () async {
    final data = await loadBook('Psaume', [note(120, 1, 134, 3)]);
    expect(data.notesForChapter(120), hasLength(1));
    expect(data.notesForChapter(127), hasLength(1));
    expect(data.notesForChapter(134), hasLength(1));
    expect(data.notesForChapter(135), isEmpty);
    expect(data.notesForVerse(127, 1), isEmpty);
  });

  test('une note de plus de 6 versets n\'est pas liée à un verset', () async {
    final data = await loadBook(
        'Genèse', [note(10, 2, 10, 32), note(11, 1, 11, 6), note(12, 1, 12, 7)]);
    expect(data.notesForVerse(10, 5), isEmpty);
    expect(data.notesForVerse(11, 6), hasLength(1));
    expect(data.notesForVerse(12, 1), isEmpty);
  });

  test('une note courte est liée à chacun de ses versets', () async {
    final data = await loadBook('Genèse', [note(2, 8, 2, 9)]);
    expect(data.notesForVerse(2, 7), isEmpty);
    expect(data.notesForVerse(2, 8), hasLength(1));
    expect(data.notesForVerse(2, 9), hasLength(1));
    expect(data.notesForVerse(2, 10), isEmpty);
    expect(data.notesForVerse(3, 8), isEmpty);
  });

  test('la référence s\'écrit selon l\'étendue de la note', () async {
    final psalms = await loadBook('Psaume', [note(120, 1, 134, 3)]);
    expect(psalms.referenceOf(psalms.notes.single), 'Psaumes 120 à 134');

    final genesis = await loadBook('Genèse',
        [note(1, 5, 1, 5), note(2, 8, 2, 9), note(11, 27, 12, 3)]);
    expect(genesis.notes.map(genesis.referenceOf),
        ['v. 5', 'v. 8–9', 'Chapitres 11 à 12']);
  });

  test('les notes d\'un chapitre suivent l\'ordre des versets', () async {
    final data = await loadBook('Genèse', [
      note(4, 9, 4, 9, 'c.'),
      note(4, 2, 4, 5, 'b.'),
      note(4, 2, 4, 2, 'a.'),
      note(3, 20, 4, 1, '0.'),
    ]);
    expect(data.notesForChapter(4).map((n) => n.text.single),
        ['0.', 'a.', 'b.', 'c.']);
  });
}
