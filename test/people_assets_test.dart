import 'dart:convert';
import 'dart:io';

import 'package:bible_app/services/people_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final graph = PeopleGraph.fromJson(
      jsonDecode(File('assets/people/people.json').readAsStringSync())
          as Map<String, dynamic>);
  final bible = jsonDecode(File('assets/bible.json').readAsStringSync())
      as Map<String, dynamic>;
  String? verse(Passage p, [int? v]) =>
      bible[p.book]?['${p.chapter}']?['${v ?? p.verse}'] as String?;
  Person named(String name) => graph.people.firstWhere((p) => p.name == name);
  Map<String, String> ties(String name) => {
        for (final t in graph.tiesOf(named(name)))
          t.person.name: t.relations.map((r) => r.label).join(' ; '),
      };

  test('tous les versets existent et sont dans l\'ordre', () {
    for (final p in graph.people) {
      for (var i = 0; i < p.verses.length; i++) {
        expect(verse(Passage.fromCode(p.verses[i])), isNotNull,
            reason: '${p.name} ${p.verses[i]}');
        if (i > 0) expect(p.verses[i], greaterThan(p.verses[i - 1]));
      }
    }
  });

  test('chaque lien rédigé cite un passage qui existe', () {
    for (final p in graph.majors) {
      for (final t in graph.tiesOf(p)) {
        for (final r in t.relations) {
          if (r.kind != LinkKind.family) {
            expect(r.passages, isNotEmpty, reason: '${p.name} ${r.label}');
          }
          for (final passage in r.passages) {
            expect(verse(passage), isNotNull, reason: passage.label);
            expect(verse(passage, passage.endVerse), isNotNull,
                reason: passage.label);
          }
        }
      }
    }
  });

  test('les personnages principaux ont une présentation et une place', () {
    expect(graph.majors.length, 206);
    for (final p in graph.majors) {
      expect(p.description, matches(RegExp(r'\.$')), reason: p.name);
      expect(p.era, inInclusiveRange(0, graph.eras.length - 1));
      expect(p.position!.dx, inInclusiveRange(0, graph.width));
      expect(p.name, isNot(matches(RegExp('^[ÉÈÊ]'))));
    }
  });

  test('deux personnages du nuage ne se recouvrent pas', () {
    for (final a in graph.majors) {
      for (final b in graph.majors) {
        if (a.id >= b.id) continue;
        expect((a.position! - b.position!).distance, greaterThan(28),
            reason: '${a.name} / ${b.name}');
      }
    }
  });

  test('personne n\'est son propre ancêtre', () {
    for (final p in graph.people) {
      expect(graph.tiesOf(p).map((t) => t.person), isNot(contains(p)));
    }
  });

  test('la famille de David', () {
    final david = ties('David');
    expect(david['Isaï'], 'père');
    expect(david['Bath-Schéba'], 'femme');
    expect(david['Salomon'], 'fils');
    expect(david['Tamar, fille de David'], 'fille');
    expect(david['Jonathan'], 'ami');
    expect(ties('Jonathan')['David'], 'ami');
    expect(ties('Salomon')['Absalom'], 'demi-frère');
  });

  test('Jésus : sa famille et ses disciples, sans Dieu dans le nuage', () {
    final jesus = ties('Jésus');
    expect(jesus['Marie, mère de Jésus'], 'mère');
    expect(jesus['Joseph, mari de Marie'], 'mari de Marie, sa mère');
    expect(jesus['Pierre'], 'apôtre');
    expect(jesus['Judas Iscariot'], 'apôtre qui le livre');
    expect(graph.people.where((p) => p.name == 'Dieu'), isEmpty);
    expect(graph.people.where((p) => p.name == 'Eternel'), isEmpty);
  });

  test('les versets sont ceux de la bonne personne', () {
    List<String> verses(String name) =>
        [for (final c in named(name).verses) Passage.fromCode(c).label];
    expect(verses('Jésus').first, 'Matthieu 1:1');
    expect(verses('Jésus'), contains('Matthieu 4:4'));
    expect(verses('Marie, mère de Jésus'), isNot(contains('Luc 24:10')));
    expect(verses('Jézabel'), isNot(contains('Apocalypse 2:20')));
    expect(ties('Roboam').keys, isNot(contains('Abichaïl')));
  });

  test('la recherche trouve les anciens noms et ignore les accents', () {
    expect(graph.search('elie').first.name, 'Elie');
    expect(graph.search('abram').map((p) => p.name), contains('Abraham'));
    expect(graph.search('saul').first.name, 'Saül');
    expect(graph.search('saul').map((p) => p.name), contains('Paul'));
    for (final (query, name) in [
      ('Bethsabée', 'Bath-Schéba'),
      ('booz', 'Boaz'),
      ('Jean Baptiste', 'Jean-Baptiste'),
      ('ponce pilate', 'Pilate'),
      ('Simon Pierre', 'Pierre'),
      ('marie madeleine', 'Marie de Magdala'),
      ('Nabuchodonosor', 'Nebucadnetsar'),
      ('arimathée', "Joseph d'Arimathée"),
    ]) {
      expect(graph.search(query).firstOrNull?.name, name, reason: query);
    }
    expect(graph.search('  '), isEmpty);
    expect(graph.search('xyz'), isEmpty);
  });

  test('les homonymes se distinguent par leur sous-titre', () {
    final azarias = graph.search('Azaria').where((p) => p.name == 'Azaria');
    expect(azarias.length, greaterThan(5));
    for (final a in azarias) {
      expect(graph.subtitleOf(a), isNotEmpty);
    }
  });
}
