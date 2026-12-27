import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';

/// Nature d'un lieu, qui décide de son dessin sur la carte.
enum PlaceKind { point, region, water, mountain }

/// Ce que l'on sait de l'emplacement d'un lieu.
enum PlaceCertainty { unknown, debated, established }

class MapPlace {
  const MapPlace({
    required this.id,
    required this.name,
    required this.kind,
    required this.certainty,
    required this.position,
  });

  factory MapPlace.fromJson(int id, List<dynamic> json) => MapPlace(
        id: id,
        name: json[0] as String,
        kind: switch (json[1]) {
          'r' => PlaceKind.region,
          'w' => PlaceKind.water,
          'm' => PlaceKind.mountain,
          _ => PlaceKind.point,
        },
        certainty: PlaceCertainty.values[json[2] as int],
        position: project((json[3] as num).toDouble(), (json[4] as num).toDouble()),
      );

  final int id;
  final String name;
  final PlaceKind kind;
  final PlaceCertainty certainty;

  /// Position sur la carte (voir [project]), sans valeur si l'emplacement
  /// est inconnu.
  final Offset position;

  bool get isLocated => certainty != PlaceCertainty.unknown;
}

/// Lieu cité dans un chapitre, avec les versets concernés.
class ChapterPlace {
  const ChapterPlace({required this.place, required this.verses});

  final MapPlace place;
  final List<int> verses;

  /// « v. 4–6, 9 »
  String get versesLabel {
    final parts = <String>[];
    for (var i = 0; i < verses.length;) {
      var j = i;
      while (j + 1 < verses.length && verses[j + 1] == verses[j] + 1) {
        j++;
      }
      parts.add(i == j ? '${verses[i]}' : '${verses[i]}–${verses[j]}');
      i = j + 1;
    }
    return 'v. ${parts.join(', ')}';
  }
}

/// Fond de carte : terres, lacs, fleuves et quelques noms pour se situer.
class MapBase {
  const MapBase({
    required this.land,
    required this.lakes,
    required this.rivers,
    this.landmarks = const [],
  });

  factory MapBase.fromJson(Map<String, dynamic> json) => MapBase(
        // Les mers intérieures sont des contours dans le contour : pair-impair.
        land: _path(json['land'] as List, close: true)
          ..fillType = PathFillType.evenOdd,
        lakes: _path(json['lakes'] as List, close: true),
        rivers: _path(json['rivers'] as List, close: false),
        landmarks: [
          for (final (i, l) in (json['landmarks'] as List).indexed)
            MapPlace.fromJson(-1 - i, [
              (l as List)[0],
              l[1],
              PlaceCertainty.established.index,
              l[2],
              l[3],
            ]),
        ],
      );

  final Path land;
  final Path lakes;
  final Path rivers;

  /// Repères d'orientation, même si le chapitre n'en parle pas.
  final List<MapPlace> landmarks;

  /// Chaque ligne est une suite d'écarts (longitude, latitude) en millièmes
  /// de degré.
  static Path _path(List<dynamic> lines, {required bool close}) {
    final path = Path();
    for (final line in lines) {
      final values = (line as List).cast<int>();
      var lon = 0, lat = 0;
      for (var i = 0; i < values.length; i += 2) {
        lon += values[i];
        lat += values[i + 1];
        final p = project(lon / 1000, lat / 1000);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      if (close) path.close();
    }
    return path;
  }
}

final double _lonScale = math.cos(33 * math.pi / 180);

/// Projection plane, en degrés de latitude, peu déformée autour d'Israël.
Offset project(double lon, double lat) => Offset(lon * _lonScale, -lat);

/// Lit la carte livrée avec l'appli (`assets/map/`).
class MapService {
  MapService({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static final MapService instance = MapService();

  final AssetBundle _bundle;
  Future<MapBase>? _base;
  Future<Map<String, Map<int, List<ChapterPlace>>>>? _places;

  Future<MapBase> loadBase() async {
    try {
      return await (_base ??= _json('base').then(MapBase.fromJson));
    } catch (_) {
      _base = null;
      rethrow;
    }
  }

  /// Lieux cités dans un chapitre, dans l'ordre du texte.
  Future<List<ChapterPlace>> placesOf(String book, int chapter) async {
    try {
      final all = await (_places ??= _json('places').then(_readPlaces));
      return all[book]?[chapter] ?? const [];
    } catch (_) {
      _places = null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _json(String name) async =>
      jsonDecode(await _bundle.loadString('assets/map/$name.json', cache: false))
          as Map<String, dynamic>;

  static Map<String, Map<int, List<ChapterPlace>>> _readPlaces(
      Map<String, dynamic> json) {
    final places = [
      for (final (i, p) in (json['places'] as List).indexed)
        MapPlace.fromJson(i, p as List),
    ];
    return {
      for (final book in (json['chapters'] as Map<String, dynamic>).entries)
        book.key: {
          for (final c in (book.value as Map<String, dynamic>).entries)
            int.parse(c.key): [
              for (final e in c.value as List)
                ChapterPlace(
                  place: places[e[0] as int],
                  verses: (e[1] as List).cast<int>(),
                ),
            ],
        },
    };
  }
}
