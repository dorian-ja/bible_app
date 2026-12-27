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

  test('les livres triés sont livrés avec toutes leurs notes', () {
    expect((books['Genèse']!['notes'] as List).length, 134);
    expect((books['Exode']!['notes'] as List).length, 85);
    expect((books['Ruth']!['notes'] as List).length, 18);
    expect((books['Psaume']!['notes'] as List).length, 117);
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
