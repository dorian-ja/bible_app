import 'package:flutter/material.dart';

import '../services/people_service.dart';
import 'people_colors.dart';

/// Fiche d'un personnage : présentation, liens et versets.
class PersonDetails extends StatefulWidget {
  const PersonDetails({
    super.key,
    required this.graph,
    required this.person,
    required this.onSelect,
    required this.onPassage,
  });

  final PeopleGraph graph;
  final Person person;
  final ValueChanged<Person> onSelect;
  final ValueChanged<Passage> onPassage;

  @override
  State<PersonDetails> createState() => _PersonDetailsState();
}

class _PersonDetailsState extends State<PersonDetails> {
  static const int _step = 12;

  /// Au-delà, les versets sont rangés par livre.
  static const int _byBook = 48;

  int _shownVerses = _step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final person = widget.person;
    final ties = widget.graph.tiesOf(person);
    final verses = person.verses;
    final body = theme.textTheme.bodyMedium?.copyWith(fontSize: 15, height: 1.5);
    return ListView(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 16 + MediaQuery.viewPaddingOf(context).bottom),
      children: [
        Text(
          person.name,
          style: theme.textTheme.titleMedium
              ?.copyWith(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          widget.graph.subtitleOf(person),
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (person.description != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(person.description!, style: body),
          ),
        for (final kind in LinkKind.values)
          ..._section(context, kind, ties),
        if (ties.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text("Aucun lien connu dans l'appli.", style: body),
          ),
        if (verses.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            verses.length == 1
                ? 'Nommé dans un verset'
                : 'Nommé dans ${verses.length} versets',
            style: theme.textTheme.bodyLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (verses.length > _byBook)
            ..._books(verses)
          else
            Wrap(
              spacing: 8,
              children: [
                for (final code in verses.take(_shownVerses))
                  _PassageChip(Passage.fromCode(code), widget.onPassage),
              ],
            ),
          if (verses.length <= _byBook && _shownVerses < verses.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _shownVerses = verses.length),
                child: const Text('Voir plus de versets'),
              ),
            ),
        ],
      ],
    );
  }

  /// Un volet par livre : ses versets ne sont construits qu'à l'ouverture.
  List<Widget> _books(List<int> verses) {
    final books = <String, List<Passage>>{};
    for (final code in verses) {
      final p = Passage.fromCode(code);
      (books[p.book] ??= []).add(p);
    }
    return [
      for (final MapEntry(key: book, value: passages) in books.entries)
        ExpansionTile(
          key: PageStorageKey('${widget.person.id} $book'),
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text(book, style: const TextStyle(fontSize: 15)),
          subtitle: Text(passages.length == 1
              ? '1 verset'
              : '${passages.length} versets'),
          expandedAlignment: Alignment.centerLeft,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final p in passages) _PassageChip(p, widget.onPassage),
              ],
            ),
          ],
        ),
    ];
  }

  List<Widget> _section(BuildContext context, LinkKind kind, List<Tie> ties) {
    final rows = [
      for (final t in ties)
        for (final r in t.relations)
          if (r.kind == kind) (t.person, r),
    ];
    if (rows.isEmpty) return const [];
    return [
      const SizedBox(height: 16),
      Text(
        kind.label,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.bold, color: kind.color(context)),
      ),
      for (final (person, relation) in rows)
        InkWell(
          onTap: () => widget.onSelect(person),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(person.name, style: const TextStyle(fontSize: 15)),
                      Text(
                        relation.label,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant),
                      ),
                      if (relation.passages.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final p in relation.passages)
                              _PassageChip(p, widget.onPassage),
                          ],
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
    ];
  }
}

class _PassageChip extends StatelessWidget {
  const _PassageChip(this.passage, this.onPassage);

  final Passage passage;
  final ValueChanged<Passage> onPassage;

  @override
  Widget build(BuildContext context) => ActionChip(
        label: Text(passage.label, style: const TextStyle(fontSize: 13)),
        tooltip: 'Lire ${passage.label}',
        visualDensity: VisualDensity.compact,
        onPressed: () => onPassage(passage),
      );
}
