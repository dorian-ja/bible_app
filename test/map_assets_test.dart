import 'dart:convert';
import 'dart:io';

import 'package:bible_app/services/map_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lit les vrais fichiers de l'appli.
class DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

void main() {
  final service = MapService(bundle: DiskBundle());
  final raw = jsonDecode(File('assets/map/places.json').readAsStringSync())
      as Map<String, dynamic>;
  final bible = jsonDecode(File('assets/bible.json').readAsStringSync())
      as Map<String, dynamic>;

  test('chaque lieu renvoie à un chapitre et à des versets de la bible', () {
    final places = raw['places'] as List;
    for (final book in (raw['chapters'] as Map<String, dynamic>).entries) {
      for (final c in (book.value as Map<String, dynamic>).entries) {
        for (final e in c.value as List) {
          expect((e as List)[0], inInclusiveRange(0, places.length - 1));
          for (final v in e[1] as List) {
            expect(bible[book.key]?[c.key]?['$v'], isNotNull,
                reason: '${book.key} ${c.key}:$v');
          }
        }
      }
    }
  });

  test('les emplacements connus tombent sur la carte', () async {
    for (final p in raw['places'] as List) {
      if ((p as List)[2] == 0) continue;
      expect(p[3], inInclusiveRange(-12, 78), reason: '$p');
      expect(p[4], inInclusiveRange(5, 50), reason: '$p');
    }
  });

  test('les noms suivent l\'orthographe de l\'appli', () {
    for (final p in raw['places'] as List) {
      expect((p as List)[0], isNot(matches(RegExp('^[ÉÈÊÀ]|Égypte'))));
    }
  });

  test('Genèse 12 : les étapes d\'Abram', () async {
    final places = await service.placesOf('Genèse', 12);
    final names = {for (final p in places) p.place.name: p};
    expect(names.keys, containsAll(['Charan', 'Sichem', 'Béthel', 'Egypte']));
    expect(names['Sichem']!.versesLabel, 'v. 6');
    expect(names['Sichem']!.place.certainty, PlaceCertainty.established);
    expect(names['Aï']!.place.certainty, PlaceCertainty.debated);
  });

  test('Josué 15 : deux villes du même nom restent distinctes', () async {
    final places = await service.placesOf('Josué', 15);
    final soco = places.where((p) => p.place.name == 'Soco').toList();
    expect(soco.map((p) => p.versesLabel), ['v. 35', 'v. 48']);
    expect((soco[0].place.position - soco[1].place.position).distance,
        greaterThan(0.2));
  });

  test('Apocalypse 18 : Babylone n\'est pas placée sur la carte', () async {
    final places = await service.placesOf('Apocalypse', 18);
    expect(places.single.place.isLocated, isFalse);
  });

  test('un chapitre sans lieu donne une liste vide', () async {
    expect(await service.placesOf('Psaume', 23), isEmpty);
  });

  test('le fond distingue la terre, la mer et les lacs', () async {
    final base = await service.loadBase();
    bool land(double lon, double lat) => base.land.contains(project(lon, lat));
    expect(land(35.23, 31.78), isTrue, reason: 'Jérusalem');
    expect(land(33.5, 32.5), isFalse, reason: 'Méditerranée');
    expect(land(33.0, 35.0), isTrue, reason: 'Chypre');
    expect(land(51.0, 42.0), isFalse, reason: 'mer Caspienne');
    expect(base.lakes.contains(project(35.59, 32.82)), isTrue,
        reason: 'mer de Galilée');
    expect(base.lakes.contains(project(35.5, 31.55)), isTrue,
        reason: 'mer Morte');
  });
}
