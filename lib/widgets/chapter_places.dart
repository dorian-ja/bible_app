import 'package:flutter/material.dart';

import '../services/map_service.dart';

/// Lieu cité dans un chapitre : nom, versets et certitude de l'emplacement.
class PlaceTile extends StatelessWidget {
  const PlaceTile({
    super.key,
    required this.item,
    required this.onTap,
    this.selected = false,
  });

  final ChapterPlace item;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final place = item.place;
    final doubt = switch (place.certainty) {
      PlaceCertainty.established => null,
      PlaceCertainty.debated => 'emplacement discuté',
      PlaceCertainty.unknown => 'emplacement inconnu',
    };
    return ListTile(
      dense: true,
      selected: selected,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(
        switch (place.kind) {
          _ when !place.isLocated => Icons.help_outline,
          PlaceKind.region => Icons.crop_free,
          PlaceKind.water => Icons.water,
          PlaceKind.mountain => Icons.landscape_outlined,
          PlaceKind.point => Icons.place_outlined,
        },
        size: 20,
      ),
      title: Text(place.name, style: const TextStyle(fontSize: 15)),
      subtitle: Text([item.versesLabel, if (doubt != null) doubt].join(' · ')),
      onTap: place.isLocated ? onTap : null,
    );
  }
}

/// Explique les repères de la carte.
class MapLegend extends StatelessWidget {
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) => Text(
        'Repère plein : emplacement bien établi. Repère creux ou « ? » : '
        'emplacement discuté. Côtes et fleuves actuels.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
}
