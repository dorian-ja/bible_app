import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/people_service.dart';
import 'people_cloud.dart';
import 'people_colors.dart';

/// Un personnage au centre, entouré de ses proches les plus directs.
class PeopleCircle extends StatelessWidget {
  const PeopleCircle({
    super.key,
    required this.person,
    required this.ties,
    required this.onSelect,
  });

  static const int maxTies = 12;

  /// Moins de proches quand la place manque, pour qu'ils restent lisibles.
  static int _limit(Size size) => size.height < 260 ? 8 : maxTies;

  final Person person;
  final List<Tie> ties;
  final ValueChanged<Person> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final shown = ties.take(_limit(constraints.biggest)).toList();
      final hidden = ties.length - shown.length;
      return Column(
        children: [
          Expanded(child: _circle(shown)),
          if (hidden > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                hidden == 1
                    ? '1 autre lien dans la fiche'
                    : '$hidden autres liens dans la fiche',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      );
    });
  }

  Widget _circle(List<Tie> shown) {
    // Deux proches du même nom : le nom complet les distingue, sinon le lien.
    String nameOf(Tie tie) {
      final p = tie.person;
      final name = shortName(p);
      if (shown.where((t) => shortName(t.person) == name).length < 2) {
        return name;
      }
      final alone = shown.where((t) => t.person.name == p.name).length < 2;
      return alone ? p.name : '$name, ${tie.relations.first.label}';
    }

    return LayoutBuilder(builder: (context, constraints) {
      final theme = Theme.of(context);
      final size = constraints.biggest;
      final center = size.center(Offset.zero);
      final box = Size(math.min(92, size.width / 4), 50);
      final rx = math.max(0.0, size.width / 2 - box.width / 2 - 2);
      final ry = math.max(0.0, size.height / 2 - box.height / 2 - 2);
      Offset place(int i) {
        // Au-delà de six proches, une ellipse sur deux est resserrée.
        final inner = shown.length > 6 && i.isOdd ? 0.68 : 1.0;
        final angle = -math.pi / 2 + 2 * math.pi * i / shown.length;
        return center +
            Offset(rx * inner * math.cos(angle), ry * inner * math.sin(angle));
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _SpokesPainter(
                center: center,
                spokes: [
                  for (final (i, t) in shown.indexed) (place(i), t.kinds),
                ],
                colors: {
                  for (final k in LinkKind.values) k: k.color(context),
                },
              ),
            ),
          ),
          for (final (i, t) in shown.indexed)
            Positioned.fromRect(
              rect: Rect.fromCenter(
                  center: place(i), width: box.width, height: box.height),
              child: _Node(
                name: nameOf(t),
                semantics: '${t.person.name}, '
                    '${t.relations.map((r) => r.label).join(', ')}',
                onTap: () => onSelect(t.person),
              ),
            ),
          Positioned.fromRect(
            rect: Rect.fromCenter(center: center, width: 120, height: 40),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  shortName(person),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: _scaler(context),
                  style: TextStyle(
                    color: theme.colorScheme.onPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

TextScaler _scaler(BuildContext context) => MediaQuery.textScalerOf(context)
    .clamp(minScaleFactor: 1, maxScaleFactor: 1.2);

class _Node extends StatelessWidget {
  const _Node({
    required this.name,
    required this.semantics,
    required this.onTap,
  });

  final String name;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border.all(color: theme.colorScheme.outline),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: _scaler(context),
                style: const TextStyle(fontSize: 12, height: 1.15),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpokesPainter extends CustomPainter {
  _SpokesPainter({
    required this.center,
    required this.spokes,
    required this.colors,
  });

  final Offset center;
  final List<(Offset, Set<LinkKind>)> spokes;
  final Map<LinkKind, Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (to, kinds) in spokes) {
      final length = (to - center).distance;
      if (length == 0) continue;
      final normal =
          Offset(-(to - center).dy, (to - center).dx) / length;
      // Deux liens de nature différente : deux traits côte à côte.
      for (final (i, kind) in kinds.indexed) {
        final shift = normal * (i - (kinds.length - 1) / 2) * 5;
        paintLink(
            canvas,
            center + shift,
            to + shift,
            kind,
            Paint()
              ..color = colors[kind]!
              ..strokeWidth = 2);
      }
    }
  }

  @override
  bool shouldRepaint(_SpokesPainter old) => true;
}
