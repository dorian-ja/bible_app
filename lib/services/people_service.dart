import 'dart:convert';

import 'package:diacritic/diacritic.dart';
import 'package:flutter/services.dart';

import '../utils/canonical_books.dart';

enum Gender { unknown, male, female }

/// Nature d'un lien entre deux personnages.
enum LinkKind { family, alliance, conflict }

/// Passage de la Bible, à ouvrir dans la lecture.
class Passage {
  const Passage(this.book, this.chapter, this.verse, [int? endVerse])
      : endVerse = endVerse ?? verse;

  /// Verset codé livre × 1 000 000 + chapitre × 1 000 + verset.
  factory Passage.fromCode(int code) => Passage(
        kCanonicalBookOrder[code ~/ 1000000 - 1],
        code ~/ 1000 % 1000,
        code % 1000,
      );

  final String book;
  final int chapter;
  final int verse;
  final int endVerse;

  String get label =>
      '$book $chapter:$verse${endVerse == verse ? '' : '–$endVerse'}';
}

class Person {
  const Person({
    required this.id,
    required this.name,
    required this.gender,
    required this.verses,
    this.era,
    this.position,
    this.description,
    this.otherNames = const [],
  });

  factory Person.fromJson(int id, List<dynamic> json) {
    var code = 0;
    return Person(
      id: id,
      name: json[0] as String,
      gender: Gender.values[json[1] as int],
      verses: [for (final d in json[2] as List) code += d as int],
      era: json.length > 3 ? json[3] as int : null,
      position: json.length > 3
          ? Offset((json[4] as num).toDouble(), (json[5] as num).toDouble())
          : null,
      description: json.length > 3 ? json[6] as String : null,
      otherNames: json.length > 7 ? (json[7] as List).cast<String>() : const [],
    );
  }

  final int id;
  final String name;
  final Gender gender;

  /// Versets qui le nomment, codés comme dans [Passage.fromCode].
  final List<int> verses;

  /// Seuls les personnages principaux ont une époque, une place dans le nuage
  /// et une présentation.
  final int? era;
  final Offset? position;
  final String? description;

  /// Autres formes du nom, pour la recherche seulement (« Bethsabée »).
  final List<String> otherNames;

  bool get isMajor => era != null;

  Passage? get firstMention =>
      verses.isEmpty ? null : Passage.fromCode(verses.first);
}

/// Ce qu'un personnage est pour un autre.
class Relation {
  const Relation(this.kind, this.label, [this.passages = const []]);

  final LinkKind kind;
  final String label;
  final List<Passage> passages;
}

/// Un proche et tout ce qui l'unit au personnage choisi.
class Tie {
  const Tie(this.person, this.relations);

  final Person person;
  final List<Relation> relations;

  Set<LinkKind> get kinds => {for (final r in relations) r.kind};
}

class CloudEdge {
  const CloudEdge(this.a, this.b, this.kind);

  final Person a;
  final Person b;
  final LinkKind kind;
}

class Era {
  const Era(this.name, this.top);

  final String name;

  /// Début de l'époque dans le nuage, de haut en bas.
  final double top;
}

class PeopleGraph {
  PeopleGraph._({
    required this.width,
    required this.eras,
    required this.people,
    required List<List<int>> parents,
    required List<List<int>> spouses,
    required List<List<int>> siblings,
    required List<dynamic> links,
  }) {
    for (final [child, parent] in parents) {
      (_parents[child] ??= []).add(parent);
      (_children[parent] ??= []).add(child);
    }
    for (final [a, b] in spouses) {
      (_spouses[a] ??= []).add(b);
      (_spouses[b] ??= []).add(a);
    }
    for (final [a, b] in siblings) {
      (_siblings[a] ??= []).add(b);
      (_siblings[b] ??= []).add(a);
    }
    for (final link in links) {
      final l = link as List;
      final a = l[0] as int, b = l[1] as int;
      final kind = switch (l[2]) {
        'f' => LinkKind.family,
        'c' => LinkKind.conflict,
        _ => LinkKind.alliance,
      };
      final passages = [
        for (final r in l[5] as List)
          Passage(kCanonicalBookOrder[((r as List)[0] as int) - 1], r[1] as int,
              r[2] as int, r[3] as int),
      ];
      (_links[a] ??= []).add((b, Relation(kind, l[3] as String, passages)));
      (_links[b] ??= []).add((a, Relation(kind, l[4] as String, passages)));
    }
  }

  factory PeopleGraph.fromJson(Map<String, dynamic> json) {
    List<List<int>> pairs(String key) =>
        [for (final p in json[key] as List) (p as List).cast<int>()];
    return PeopleGraph._(
      width: (json['width'] as num).toDouble(),
      eras: [
        for (final e in json['eras'] as List)
          Era((e as List)[0] as String, (e[1] as num).toDouble()),
      ],
      people: [
        for (final (i, p) in (json['people'] as List).indexed)
          Person.fromJson(i, p as List),
      ],
      parents: pairs('parents'),
      spouses: pairs('spouses'),
      siblings: pairs('siblings'),
      links: json['links'] as List,
    );
  }

  final double width;
  final List<Era> eras;
  final List<Person> people;

  final Map<int, List<int>> _parents = {};
  final Map<int, List<int>> _children = {};
  final Map<int, List<int>> _spouses = {};
  final Map<int, List<int>> _siblings = {};
  final Map<int, List<(int, Relation)>> _links = {};

  late final List<Person> majors = [
    for (final p in people)
      if (p.isMajor) p,
  ];

  late final double height =
      majors.map((p) => p.position!.dy).reduce((a, b) => a > b ? a : b) + 60;

  /// Liens dessinés dans le nuage, un par paire et par nature.
  late final List<CloudEdge> cloudEdges = [
    for (final p in majors)
      for (final tie in tiesOf(p))
        if (tie.person.isMajor && p.id < tie.person.id)
          for (final kind in tie.kinds) CloudEdge(p, tie.person, kind),
  ];

  late final Map<int, int> _majorDegrees = () {
    final degrees = <int, int>{};
    for (final e in cloudEdges) {
      degrees.update(e.a.id, (d) => d + 1, ifAbsent: () => 1);
      degrees.update(e.b.id, (d) => d + 1, ifAbsent: () => 1);
    }
    return degrees;
  }();

  /// Nombre de liens d'un personnage dans le nuage.
  int degreeOf(Person p) => _majorDegrees[p.id] ?? 0;

  /// Tous les proches, les plus directs d'abord.
  List<Tie> tiesOf(Person p) {
    final found = <int, List<Relation>>{};
    final ranks = <int, int>{};
    void add(int id, int rank, Relation relation) {
      if (id == p.id) return;
      (found[id] ??= []).add(relation);
      ranks[id] = ranks.containsKey(id) && ranks[id]! < rank ? ranks[id]! : rank;
    }

    Relation family(int id, String male, String female, String unknown) =>
        Relation(
            LinkKind.family,
            switch (people[id].gender) {
              Gender.male => male,
              Gender.female => female,
              Gender.unknown => unknown,
            });

    final parents = _parents[p.id] ?? const <int>[];
    for (final id in parents) {
      add(id, 0, family(id, 'père', 'mère', 'parent'));
    }
    for (final id in _spouses[p.id] ?? const <int>[]) {
      add(id, 1, family(id, 'mari', 'femme', 'conjoint'));
    }
    for (final (id, relation) in _links[p.id] ?? const <(int, Relation)>[]) {
      add(id, 2, relation);
    }
    for (final id in _children[p.id] ?? const <int>[]) {
      add(id, 3, family(id, 'fils', 'fille', 'enfant'));
    }
    final siblings = <int>{
      ...?_siblings[p.id],
      for (final parent in parents) ...?_children[parent],
    };
    for (final id in siblings) {
      final half = _areHalfSiblings(p.id, id);
      add(
          id,
          4,
          half
              ? family(id, 'demi-frère', 'demi-sœur', 'demi-frère ou demi-sœur')
              : family(id, 'frère', 'sœur', 'frère ou sœur'));
    }

    final ids = found.keys.toList()
      ..sort((a, b) {
        final byRank = ranks[a]!.compareTo(ranks[b]!);
        return byRank != 0
            ? byRank
            : people[b].verses.length.compareTo(people[a].verses.length);
      });
    return [for (final id in ids) Tie(people[id], found[id]!)];
  }

  /// Vrai seulement si les deux couples de parents sont connus et diffèrent.
  bool _areHalfSiblings(int a, int b) {
    final pa = _parents[a]?.toSet() ?? const <int>{};
    final pb = _parents[b]?.toSet() ?? const <int>{};
    return pa.length == 2 &&
        pb.length == 2 &&
        pa.intersection(pb).length == 1;
  }

  /// Distingue les homonymes : « fils de Jacob », « Nombres 1:5 ».
  String subtitleOf(Person p) {
    if (p.isMajor) return eras[p.era!].name;
    final parents = _parents[p.id];
    if (parents != null && parents.isNotEmpty) {
      final son = switch (p.gender) {
        Gender.female => 'fille',
        Gender.male => 'fils',
        Gender.unknown => 'enfant',
      };
      final name = people[parents.first].name;
      final of = 'AEIOUYHÉÈÊ'.contains(name[0]) ? "d'" : 'de ';
      return '$son $of$name';
    }
    return p.firstMention?.label ?? '';
  }

  /// Noms qui commencent par [query], puis ceux qui en ont tous les mots, puis
  /// les personnages dont la présentation les cite (« Abram », « Saul »).
  List<Person> search(String query) {
    final q = _plain(query);
    if (q.isEmpty) return const [];
    final words = q.split(' ');
    bool has(String text) {
      final parts = text.split(' ');
      return words.every((w) => parts.any((p) => p.startsWith(w)));
    }

    final starts = <Person>[], named = <Person>[], described = <Person>[];
    for (final p in people) {
      final names = [_plain(p.name), for (final n in p.otherNames) _plain(n)];
      if (names.any((n) => n.startsWith(q))) {
        starts.add(p);
      } else if (names.any(has)) {
        named.add(p);
      } else if (p.description != null &&
          has('${names.join(' ')} ${_plain(p.description!)}')) {
        described.add(p);
      }
    }
    int byFame(Person a, Person b) => b.verses.length.compareTo(a.verses.length);
    return [
      ...starts..sort(byFame),
      ...named..sort(byFame),
      ...described..sort(byFame),
    ];
  }

  /// Sans accents ni majuscules ; tirets et apostrophes valent des espaces.
  static String _plain(String text) => removeDiacritics(text.toLowerCase())
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim();
}

/// Lit les personnages livrés avec l'appli (`assets/people/`).
class PeopleService {
  PeopleService({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static final PeopleService instance = PeopleService();

  final AssetBundle _bundle;
  Future<PeopleGraph>? _graph;

  Future<PeopleGraph> load() async {
    try {
      return await (_graph ??= _read());
    } catch (_) {
      _graph = null;
      rethrow;
    }
  }

  Future<PeopleGraph> _read() async => PeopleGraph.fromJson(
        jsonDecode(await _bundle.loadString('assets/people/people.json',
            cache: false)) as Map<String, dynamic>,
      );
}
