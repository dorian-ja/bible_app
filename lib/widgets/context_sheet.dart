import 'package:flutter/material.dart';

import '../services/context_service.dart';

/// Ouvre le panneau « Contexte » sur un chapitre, ou sur un seul verset.
Future<void> showContextSheet(
  BuildContext context, {
  required BookContext data,
  required int chapter,
  int? verse,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    clipBehavior: Clip.antiAlias,
    builder: (_) => ContextSheet(data: data, chapter: chapter, verse: verse),
  );
}

class ContextSheet extends StatelessWidget {
  const ContextSheet({
    super.key,
    required this.data,
    required this.chapter,
    this.verse,
  });

  final BookContext data;
  final int chapter;
  final int? verse;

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
      length: 2,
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
                      for (final label in ['Ce $passage', 'Le livre'])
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
                    children: tabs.index == 1
                        ? [for (final s in data.intro) _IntroSection(s)]
                        : [
                            for (final n in notes)
                              _NoteTile(note: n, reference: data.referenceOf(n)),
                            if (notes.isEmpty)
                              Text(
                                'Pas de note de contexte pour ce $passage. '
                                "L'onglet « Le livre » donne le cadre général.",
                                style: _bodyStyle(context),
                              ),
                          ],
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
