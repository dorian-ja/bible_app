import 'package:flutter/material.dart';

import '../services/map_service.dart';
import '../widgets/bible_map.dart';
import '../widgets/chapter_places.dart';

/// Carte en plein écran des lieux d'un chapitre, avec leur liste.
class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.title,
    required this.base,
    required this.places,
    this.initial,
  });

  final String title;
  final MapBase base;
  final List<ChapterPlace> places;
  final ChapterPlace? initial;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  late ChapterPlace? _selected = widget.initial;
  final ScrollController _list = ScrollController();

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    // Le lieu choisi remonte en tête de liste : on le voit sans chercher.
    final ordered = [
      if (selected != null) selected,
      ...widget.places.where((p) => p != selected),
    ];
    final map = BibleMap(
      base: widget.base,
      places: widget.places,
      selected: selected,
      onSelect: _select,
    );
    final list = ListView(
      controller: _list,
      padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
      children: [
        for (final p in ordered)
          PlaceTile(
            item: p,
            selected: p == selected,
            onTap: () => _select(p),
          ),
        const Padding(padding: EdgeInsets.all(16), child: MapLegend()),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth > box.maxHeight
              ? Row(children: [
                  Expanded(flex: 3, child: map),
                  Expanded(flex: 2, child: list),
                ])
              : Column(children: [
                  Expanded(flex: 3, child: map),
                  Expanded(flex: 2, child: list),
                ]),
        ),
      ),
    );
  }

  void _select(ChapterPlace? place) {
    setState(() => _selected = place);
    if (place != null && _list.hasClients) _list.jumpTo(0);
  }
}
