import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _types = {
  'Époque',
  'Lieu',
  'Coutume',
  'Culture',
  'Pouvoir',
  'Objet',
  'Mesure',
};

dynamic _json(String path) => jsonDecode(File(path).readAsStringSync());

Iterable<String> _allTexts(Map<String, dynamic> data) => [
      for (final s in data['intro'] as List) ...(s['text'] as List).cast<String>(),
      for (final n in data['notes'] as List) ...(n['text'] as List).cast<String>(),
    ];

void main() {
  final index = _json('assets/context/index.json') as Map<String, dynamic>;
  final bible = _json('assets/bible.json') as Map<String, dynamic>;
  final books = {
    for (final e in index.entries)
      e.key: _json('assets/context/${e.value}.json') as Map<String, dynamic>,
  };

  test('les 66 livres sont livrés avec toutes leurs notes', () {
    expect(books.keys, unorderedEquals(bible.keys));
    expect({
      for (final e in books.entries) e.key: (e.value['notes'] as List).length,
    }, {
      'Genèse': 134,
      'Exode': 85,
      'Lévitique': 70,
      'Nombres': 101,
      'Deutéronome': 109,
      'Josué': 84,
      'Juges': 85,
      'Ruth': 18,
      '1 Samuel': 83,
      '2 Samuel': 66,
      '1 Rois': 110,
      '2 Rois': 110,
      '1 Chroniques': 24,
      '2 Chroniques': 88,
      'Esdras': 43,
      'Néhémie': 43,
      'Esther': 26,
      'Job': 45,
      'Psaume': 117,
      'Proverbes': 22,
      'Ecclésiaste': 6,
      'Cantique Des Cantiqu': 26,
      'Ésaïe': 126,
      'Jérémie': 138,
      'Lamentations': 12,
      'Ézéchiel': 100,
      'Daniel': 57,
      'Osée': 30,
      'Joël': 8,
      'Amos': 49,
      'Abdias': 6,
      'Jonas': 9,
      'Michée': 20,
      'Nahum': 12,
      'Habacuc': 4,
      'Sophonie': 11,
      'Aggée': 9,
      'Zacharie': 44,
      'Malachie': 7,
      'Matthieu': 98,
      'Marc': 78,
      'Luc': 164,
      'Jean': 82,
      'Actes': 100,
      'Romains': 24,
      '1 Corinthiens': 28,
      '2 Corinthiens': 9,
      'Galates': 9,
      'Éphésiens': 7,
      'Philippiens': 5,
      'Colossiens': 10,
      '1 Thessaloniciens': 8,
      '2 Thessaloniciens': 2,
      '1 Timothée': 9,
      '2 Timothée': 6,
      'Tite': 3,
      'Philémon': 3,
      'Hébreux': 20,
      'Jacques': 6,
      '1 Pierre': 8,
      '2 Pierre': 4,
      '1 Jean': 0,
      '2 Jean': 0,
      '3 Jean': 1,
      'Jude': 3,
      'Apocalypse': 39,
    });
  });

  test('chaque fichier porte le nom de livre utilisé par l\'appli', () {
    for (final e in books.entries) {
      expect(e.value['book'], e.key);
      expect(bible.containsKey(e.key), isTrue, reason: e.key);
    }
  });

  test('chaque note désigne des versets qui existent dans la bible', () {
    for (final e in books.entries) {
      for (final n in e.value['notes'] as List) {
        final book = bible[e.key] as Map<String, dynamic>;
        final reason = '${e.key} $n';
        expect(book['${n['c']}']?['${n['v']}'], isNotNull, reason: reason);
        expect(book['${n['c2']}']?['${n['v2']}'], isNotNull, reason: reason);
        expect(n['c2'] * 1000 + n['v2'],
            greaterThanOrEqualTo(n['c'] * 1000 + n['v'] as num),
            reason: reason);
      }
    }
  });

  test('chaque note a un type connu', () {
    for (final e in books.entries) {
      for (final n in e.value['notes'] as List) {
        expect(_types, contains(n['type']), reason: '${e.key} $n');
      }
    }
  });

  test('chaque livre a une introduction', () {
    for (final e in books.entries) {
      expect(e.value['intro'] as List, isNotEmpty, reason: e.key);
    }
  });

  test('les textes sont complets et ne renvoient pas à d\'autres notes', () {
    for (final e in books.entries) {
      for (final t in _allTexts(e.value)) {
        expect(t.trim(), t);
        expect(t, isNotEmpty);
        expect(t, isNot(matches(RegExp(r"•|note d['’]étude|voir note|Cette note|  "))));
        expect(t, matches(RegExp(r'[.!?»)]$')), reason: t);
        expect(t, isNot(matches(RegExp('["“”]'))), reason: t);
      }
    }
  });

  test('les noms propres suivent l\'orthographe de l\'appli', () {
    for (final e in books.entries) {
      for (final t in _allTexts(e.value)) {
        expect(t, isNot(matches(RegExp('Ésaü|Éternel|Égypte|Édom|Éphraïm'))),
            reason: t);
      }
    }
  });

  test('Psaume 22.18 : le tirage au sort est présenté comme un jeu', () {
    final note = (books['Psaume']!['notes'] as List).singleWhere(
        (n) => n['c'] == 22 && '${n['text']}'.contains('tirage au sort'));
    expect(note['v'], 18);
    expect('${note['text']}', contains('jeu de hasard'));
  });

  test('Psaume 72.10 : Séba est en Arabie, comme dans le texte de l\'appli', () {
    final note = (books['Psaume']!['notes'] as List)
        .firstWhere((n) => n['c'] == 72 && n['v'] == 10);
    expect((note['text'] as List).join(' '), matches(RegExp(r'Séba[^.]*Arabie')));
  });
}
