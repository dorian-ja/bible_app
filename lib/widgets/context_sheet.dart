import 'package:flutter/material.dart';

import '../pages/map_page.dart';
import '../services/context_service.dart';
import '../services/map_service.dart';
import 'bible_map.dart';
import 'chapter_places.dart';

/// Ouvre le panneau « Contexte » sur un chapitre, ou sur un seul verset.
Future<void> showContextSheet(
  BuildContext context, {
  required BookContext data,
  required int chapter,
  int? verse,
  MapService? mapService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    clipBehavior: Clip.antiAlias,
    builder: (_) => ContextSheet(
      data: data,
      chapter: chapter,
      verse: verse,
      mapService: mapService,
    ),
  );
}

class ContextSheet extends StatelessWidget {
  const ContextSheet({
    super.key,
    required this.data,
    required this.chapter,
    this.verse,
    this.mapService,
  });

  final BookContext data;
  final int chapter;
  final int? verse;
  final MapService? mapService;

  @override
  Widget build(BuildContext context) {
    final verse = this.verse;
    final passage = verse != null
        ? 'verset'
        : data.book == 'Psaume'
            ? 'psaume'
            : 'chapitre';
    final notes = verse == null
        ? data.notesForChapter(chapter)
        : data.notesForVerse(chapter, verse);
    final reference =
        '${data.book} $chapter${verse == null ? '' : ':$verse'}';

    return DefaultTabController(
      length: 3,
      child: DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          final tabs = DefaultTabController.of(context);
          return CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverToBoxAdapter(child: _Header(reference: reference)),
              PinnedHeaderSliver(
                child: Material(
                  color: Theme.of(context).bottomSheetTheme.backgroundColor ??
                      Theme.of(context).colorScheme.surfaceContainerLow,
                  child: TabBar(
                    onTap: (_) => scrollController.jumpTo(0),
                    tabs: [
                      for (final label in ['Ce $passage', 'Le livre', 'Carte'])
                        Tab(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(label),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                    16, 16, 16, 16 + MediaQuery.viewPaddingOf(context).bottom),
                sliver: ListenableBuilder(
                  listenable: tabs,
                  builder: (context, _) => SliverList.list(
                    children: switch (tabs.index) {
                      0 => [
                          for (final n in notes)
                            _NoteTile(note: n, reference: data.referenceOf(n)),
                          if (notes.isEmpty)
                            Text(
                              'Pas de note de contexte pour ce $passage. '
                              "L'onglet « Le livre » donne le cadre général.",
                              style: _bodyStyle(context),
                            ),
                        ],
                      1 => [for (final s in data.intro) _IntroSection(s)],
                      _ => [
                          _MapSection(
                            book: data.book,
                            chapter: chapter,
                            service: mapService ?? MapService.instance,
                          ),
                        ],
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

TextStyle? _bodyStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, height: 1.5);

class _Header extends StatelessWidget {
  const _Header({required this.reference});

  final String reference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(
            'Contexte',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(
            reference,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, required this.reference});

  final ContextNote note;
  final String reference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                reference,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  note.type,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          for (final paragraph in note.text)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(paragraph, style: _bodyStyle(context)),
            ),
        ],
      ),
    );
  }
}

class _IntroSection extends StatelessWidget {
  const _IntroSection(this.section);

  final ContextSection section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          for (final paragraph in section.text)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(paragraph, style: _bodyStyle(context)),
            ),
        ],
      ),
    );
  }
}

/// Aperçu de la carte et lieux du chapitre. La carte s'ouvre en plein écran
/// pour ne pas mêler ses gestes au défilement du panneau.
class _MapSection extends StatefulWidget {
  const _MapSection({
    required this.book,
    required this.chapter,
    required this.service,
  });

  final String book;
  final int chapter;
  final MapService service;

  @override
  State<_MapSection> createState() => _MapSectionState();
}

class _MapSectionState extends State<_MapSection> {
  /// Au-delà, la carte en plein écran donne la liste entière.
  static const int _maxTiles = 20;

  late Future<(MapBase, List<ChapterPlace>)> _data = _load();

  Future<(MapBase, List<ChapterPlace>)> _load() async => (
        await widget.service.loadBase(),
        await widget.service.placesOf(widget.book, widget.chapter),
      );

  void _open(MapBase base, List<ChapterPlace> places, [ChapterPlace? place]) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MapPage(
        title: 'Carte – ${widget.book} ${widget.chapter}',
        base: base,
        places: places,
        initial: place,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final chapterName = widget.book == 'Psaume' ? 'psaume' : 'chapitre';
    return FutureBuilder(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("La carte n'a pas pu être chargée.",
                  style: _bodyStyle(context)),
              TextButton(
                onPressed: () => setState(() {
                  _data = _load()..ignore();
                }),
                child: const Text('Réessayer'),
              ),
            ],
          );
        }
        final data = snapshot.data;
        if (data == null) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final (base, places) = data;
        if (places.isEmpty) {
          return Text('Aucun lieu repéré dans ce $chapterName.',
              style: _bodyStyle(context));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (places.any((p) => p.place.isLocated)) ...[
              Semantics(
                button: true,
                label: 'Ouvrir la carte',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        BibleMap(base: base, places: places),
                        const Positioned(
                          right: 8,
                          top: 8,
                          child: _OpenHint(),
                        ),
                        Positioned.fill(
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(onTap: () => _open(base, places)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            const MapLegend(),
            const SizedBox(height: 8),
            for (final p in places.take(_maxTiles))
              Material(
                type: MaterialType.transparency,
                child:
                    PlaceTile(item: p, onTap: () => _open(base, places, p)),
              ),
            if (places.length > _maxTiles)
              TextButton(
                onPressed: () => _open(base, places),
                child: Text('Voir les ${places.length} lieux'),
              ),
          ],
        );
      },
    );
  }
}

class _OpenHint extends StatelessWidget {
  const _OpenHint();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: 18,
      backgroundColor: colors.surface.withValues(alpha: 0.9),
      child: Icon(Icons.open_in_full, size: 18, color: colors.onSurface),
    );
  }
}
