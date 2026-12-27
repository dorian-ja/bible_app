import 'package:flutter/material.dart';

import '../services/people_service.dart';
import '../widgets/people_circle.dart';
import '../widgets/people_cloud.dart';
import '../widgets/people_colors.dart';
import '../widgets/person_details.dart';

/// Où l'on en était : gardé d'une ouverture de la page à l'autre, pour
/// reprendre après la lecture d'un verset.
class PeopleTrail {
  /// Personnages ouverts l'un après l'autre ; vide, on voit le nuage.
  final List<Person> path = [];
  CloudView? view;
}

/// Les personnages de la Bible et ce qui les unit.
class PeoplePage extends StatefulWidget {
  const PeoplePage(
      {super.key, required this.onPassage, this.service, this.trail});

  /// Ouvre un passage dans la lecture.
  final ValueChanged<Passage> onPassage;
  final PeopleService? service;
  final PeopleTrail? trail;

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  late Future<PeopleGraph> _graph = _load();

  late final PeopleTrail _trail = widget.trail ?? PeopleTrail();
  List<Person> get _path => _trail.path;
  Set<LinkKind> _kinds = LinkKind.values.toSet();

  // L'erreur est affichée par le FutureBuilder, même si elle le devance.
  Future<PeopleGraph> _load() =>
      (widget.service ?? PeopleService.instance).load()..ignore();

  void _open(Person person) {
    if (_path.isNotEmpty && _path.last == person) return;
    setState(() => _path.add(person));
  }

  void _toggle(LinkKind kind) => setState(() => _kinds = _kinds.contains(kind)
      ? _kinds.difference({kind})
      : {..._kinds, kind});

  void _openPassage(Passage passage) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onPassage(passage);
  }

  Future<void> _search(PeopleGraph graph) async {
    final person =
        await showSearch(context: context, delegate: _PeopleSearch(graph));
    if (person != null && mounted) _open(person);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _path.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _path.isNotEmpty) setState(_path.removeLast);
      },
      child: FutureBuilder(
        future: _graph,
        builder: (context, snapshot) {
          final graph = snapshot.data;
          return Scaffold(
            // Le clavier de la recherche ne doit pas déplacer le nuage.
            resizeToAvoidBottomInset: false,
            appBar: AppBar(
              title: const Text('Personnages'),
              actions: [
                if (_path.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.hub_outlined),
                    tooltip: 'Revenir au nuage',
                    onPressed: () => setState(_path.clear),
                  ),
                if (graph != null)
                  IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: 'Chercher un personnage',
                    onPressed: () => _search(graph),
                  ),
              ],
            ),
            body: graph != null
                ? SafeArea(top: false, child: _body(graph))
                : Center(
                    child: snapshot.hasError
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                  "Les personnages n'ont pas pu être chargés."),
                              TextButton(
                                onPressed: () => setState(() {
                                  _graph = _load();
                                }),
                                child: const Text('Réessayer'),
                              ),
                            ],
                          )
                        : const CircularProgressIndicator(),
                  ),
          );
        },
      ),
    );
  }

  Widget _body(PeopleGraph graph) {
    final person = _path.lastOrNull;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final kind in LinkKind.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(kind.label),
                      avatar: Icon(Icons.circle,
                          size: 12, color: kind.color(context)),
                      showCheckmark: false,
                      selected: _kinds.contains(kind),
                      onSelected: (_) => _toggle(kind),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: person == null
              ? PeopleCloud(
                  graph: graph,
                  kinds: _kinds,
                  onSelect: _open,
                  initialView: _trail.view,
                  onViewChanged: (view) => _trail.view = view,
                )
              : _personView(graph, person),
        ),
      ],
    );
  }

  Widget _personView(PeopleGraph graph, Person person) {
    final ties = [
      for (final t in graph.tiesOf(person))
        if (t.kinds.any(_kinds.contains))
          Tie(t.person, [
            for (final r in t.relations)
              if (_kinds.contains(r.kind)) r,
          ]),
    ];
    final circle = PeopleCircle(person: person, ties: ties, onSelect: _open);
    final details = PersonDetails(
      key: ValueKey(person.id),
      graph: graph,
      person: person,
      onSelect: _open,
      onPassage: _openPassage,
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth > box.maxHeight
          ? Row(children: [
              Expanded(child: circle),
              const VerticalDivider(width: 1),
              Expanded(child: details),
            ])
          : Column(children: [
              Expanded(child: circle),
              const Divider(height: 1),
              Expanded(child: details),
            ]),
    );
  }
}

class _PeopleSearch extends SearchDelegate<Person?> {
  _PeopleSearch(this.graph) : super(searchFieldLabel: 'Nom du personnage');

  final PeopleGraph graph;

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        hintStyle: TextStyle(color: Colors.white70),
      ),
      textTheme: theme.textTheme.copyWith(
        titleLarge: theme.textTheme.titleLarge
            ?.copyWith(color: Colors.white, fontSize: 18),
      ),
      textSelectionTheme:
          const TextSelectionThemeData(cursorColor: Colors.white),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.clear),
            tooltip: 'Effacer',
            onPressed: () => query = '',
          ),
      ];

  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);

  @override
  Widget buildSuggestions(BuildContext context) {
    // Sans recherche : les principaux, dans l'ordre de l'histoire.
    final results = query.trim().isEmpty ? graph.majors : graph.search(query);
    if (results.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Aucun personnage trouvé.'),
        ),
      );
    }
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, i) {
        final p = results[i];
        return ListTile(
          title: Text(p.name),
          subtitle: Text(graph.subtitleOf(p)),
          onTap: () => close(context, p),
        );
      },
    );
  }
}
