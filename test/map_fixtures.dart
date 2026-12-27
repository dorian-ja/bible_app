import 'package:bible_app/services/map_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

ChapterPlace chapterPlace(
  int id,
  String name,
  List<int> verses, {
  PlaceKind kind = PlaceKind.point,
  PlaceCertainty certainty = PlaceCertainty.established,
  double lon = 35.2,
  double lat = 31.8,
}) =>
    ChapterPlace(
      place: MapPlace(
        id: id,
        name: name,
        kind: kind,
        certainty: certainty,
        position: project(lon, lat),
      ),
      verses: verses,
    );

final sichem = chapterPlace(1, 'Sichem', [6], lon: 35.28, lat: 32.21);
final ai = chapterPlace(2, 'Aï', [8],
    certainty: PlaceCertainty.debated, lon: 35.26, lat: 31.92);
final nod = chapterPlace(3, 'Nod', [16], certainty: PlaceCertainty.unknown);
final egypte = chapterPlace(4, 'Egypte', [10, 11, 14],
    kind: PlaceKind.region, lon: 31.3, lat: 30.1);

final emptyBase = MapBase(land: Path(), lakes: Path(), rivers: Path());

class FakeMapService implements MapService {
  FakeMapService(this.places, {this.fails = false});

  final List<ChapterPlace> places;
  final bool fails;

  @override
  Future<MapBase> loadBase() =>
      fails ? Future.error(Exception('illisible')) : SynchronousFuture(emptyBase);

  @override
  Future<List<ChapterPlace>> placesOf(String book, int chapter) =>
      SynchronousFuture(places);
}
