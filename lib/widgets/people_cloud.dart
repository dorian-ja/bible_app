import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../services/people_service.dart';
import 'people_colors.dart';

/// Cadrage du nuage : point du nuage en haut à gauche, et zoom.
class CloudView {
  const CloudView(this.origin, this.scale);

  final Offset origin;
  final double scale;

  static const double maxScale = 3;

  Offset toScreen(Offset p) => (p - origin) * scale;

  Offset toCloud(Offset p) => p / scale + origin;

  /// Garde le nuage à l'écran ; centré s'il est plus étroit que l'écran.
  CloudView clamped(Size screen, Size cloud) {
    final s = scale.clamp(_minScale(screen, cloud), maxScale);
    double axis(double o, double screen, double cloud) {
      final visible = screen / s;
      return visible >= cloud
          ? (cloud - visible) / 2
          : o.clamp(0.0, cloud - visible);
    }

    return CloudView(
      Offset(axis(origin.dx, screen.width, cloud.width),
          axis(origin.dy, screen.height, cloud.height)),
      s,
    );
  }

  static double _minScale(Size screen, Size cloud) => math.min(maxScale,
      math.min(screen.width / cloud.width, screen.height / cloud.height));

  CloudView zoomed(double factor, Offset focus) {
    final target = scale * factor;
    return CloudView(toCloud(focus) - focus / target, target);
  }
}

/// Nuage des personnages principaux ; le temps va de haut en bas.
class PeopleCloud extends StatefulWidget {
  const PeopleCloud({
    super.key,
    required this.graph,
    required this.kinds,
    required this.onSelect,
    this.initialView,
    this.onViewChanged,
  });

  final PeopleGraph graph;
  final Set<LinkKind> kinds;
  final ValueChanged<Person> onSelect;

  /// Cadrage à retrouver, sinon le début de l'histoire.
  final CloudView? initialView;
  final ValueChanged<CloudView>? onViewChanged;

  @override
  State<PeopleCloud> createState() => _PeopleCloudState();
}

class _PeopleCloudState extends State<PeopleCloud> {
  static const double _tapRadius = 30;

  late CloudView? _view = widget.initialView;
  Size _size = Size.zero;
  double _gestureScale = 1;
  Map<int, TextPainter> _names = const {};
  List<TextPainter> _eras = const [];

  /// Emplacement des noms au dernier dessin : on peut les toucher.
  final Map<int, Rect> _nameRects = {};

  /// Un peu de vide en bas : les boutons ne cachent pas les derniers noms.
  Size get _cloud => Size(widget.graph.width, widget.graph.height + 90);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disposeLabels();
    final theme = Theme.of(context);
    final font = theme.textTheme.bodyMedium ?? const TextStyle();
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: 1, maxScaleFactor: 1.6);
    TextPainter label(String text, TextStyle style) => TextPainter(
          text: TextSpan(text: text, style: font.merge(style)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
    _names = {
      for (final p in widget.graph.majors)
        p.id: label(
            shortName(p),
            TextStyle(
              color: theme.colorScheme.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            )),
    };
    _eras = [
      for (final e in widget.graph.eras)
        label(
            e.name,
            TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 13,
              fontStyle: FontStyle.italic,
            )),
    ];
  }

  @override
  void dispose() {
    _disposeLabels();
    super.dispose();
  }

  void _disposeLabels() {
    for (final l in [..._names.values, ..._eras]) {
      l.dispose();
    }
    _names = const {};
    _eras = const [];
  }

  void _move(CloudView view) {
    setState(() => _view = view.clamped(_size, _cloud));
    widget.onViewChanged?.call(_view!);
  }

  void _onTap(TapUpDetails details) {
    Person? nearest;
    var best = _tapRadius;
    for (final p in widget.graph.majors) {
      if (_nameRects[p.id]?.inflate(2).contains(details.localPosition) ??
          false) {
        nearest = p;
        break;
      }
      final d =
          (_view!.toScreen(p.position!) - details.localPosition).distance;
      if (d < best) {
        best = d;
        nearest = p;
      }
    }
    if (nearest != null) widget.onSelect(nearest);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final view = _view!;
    final factor = details.scale / _gestureScale;
    _gestureScale = details.scale;
    _move(CloudView(
            view.origin - details.focalPointDelta / view.scale, view.scale)
        .zoomed(factor, details.localFocalPoint));
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final view = _view!;
    // Molette : on descend dans le temps. Le zoom a ses boutons.
    _move(CloudView(view.origin + event.scrollDelta / view.scale, view.scale));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (size != _size || _view == null) {
        final view = _view;
        // À l'ouverture : toute la largeur, au début de l'histoire. Quand
        // l'écran tourne, le même endroit reste au centre.
        _view = (view == null
                ? CloudView(
                    Offset.zero, math.min(size.width / _cloud.width, 1.4))
                : _size.isEmpty
                    ? view
                    : CloudView(
                        view.toCloud(_size.center(Offset.zero)) -
                            size.center(Offset.zero) / view.scale,
                        view.scale))
            .clamped(size, _cloud);
        _size = size;
      }
      final center = size.center(Offset.zero);
      return ClipRect(
        child: Stack(
          children: [
            Semantics(
              label: 'Nuage des personnages. La recherche en donne la liste.',
              child: Listener(
                onPointerSignal: _onPointerSignal,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: _onTap,
                  onScaleStart: (_) => _gestureScale = 1,
                  onScaleUpdate: _onScaleUpdate,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: size,
                      painter: _CloudPainter(
                        graph: widget.graph,
                        kinds: widget.kinds,
                        view: _view!,
                        names: _names,
                        nameRects: _nameRects,
                        eras: _eras,
                        colors: {
                          for (final k in LinkKind.values) k: k.color(context),
                        },
                        scheme: Theme.of(context).colorScheme,
                        background: Theme.of(context).scaffoldBackgroundColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Column(
                children: [
                  IconButton.filledTonal(
                    icon: const Icon(Icons.add),
                    tooltip: 'Zoomer',
                    onPressed: () => _move(_view!.zoomed(1.5, center)),
                  ),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.remove),
                    tooltip: 'Dézoomer',
                    onPressed: () => _move(_view!.zoomed(1 / 1.5, center)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// Dans le nuage, l'entourage suffit à distinguer les homonymes.
String shortName(Person p) => p.name.split(',').first;

class _CloudPainter extends CustomPainter {
  _CloudPainter({
    required this.graph,
    required this.kinds,
    required this.view,
    required this.names,
    required this.nameRects,
    required this.eras,
    required this.colors,
    required this.scheme,
    required this.background,
  });

  final PeopleGraph graph;
  final Set<LinkKind> kinds;
  final CloudView view;
  final Map<int, TextPainter> names;

  /// Rempli au dessin, pour savoir quel nom est touché.
  final Map<int, Rect> nameRects;
  final List<TextPainter> eras;
  final Map<LinkKind, Color> colors;
  final ColorScheme scheme;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Offset.zero & size;
    final near = screen.inflate(60);

    final taken = <Rect>[];
    for (final (i, era) in graph.eras.indexed) {
      final y = view.toScreen(Offset(0, era.top)).dy;
      if (y < -20 || y > size.height) continue;
      canvas.drawLine(Offset(0, y), Offset(size.width, y),
          Paint()..color = scheme.outlineVariant);
      final title = Offset(12, y + 6) & eras[i].size;
      eras[i].paint(canvas, title.topLeft);
      taken.add(title);
    }

    for (final e in graph.cloudEdges) {
      if (!kinds.contains(e.kind)) continue;
      final a = view.toScreen(e.a.position!), b = view.toScreen(e.b.position!);
      if (!near.overlaps(Rect.fromPoints(a, b).inflate(1))) continue;
      paintLink(
          canvas,
          a,
          b,
          e.kind,
          Paint()
            ..color = colors[e.kind]!.withValues(alpha: 0.55)
            ..strokeWidth = 1.4);
    }

    // Les personnages les plus liés gardent leur nom quand la place manque.
    final people = [
      for (final p in graph.majors)
        if (near.contains(view.toScreen(p.position!))) p,
    ]..sort((a, b) => graph.degreeOf(b).compareTo(graph.degreeOf(a)));
    nameRects.clear();
    final dots = <Rect>[];
    for (final p in people) {
      final at = view.toScreen(p.position!);
      final radius = _radius(p);
      canvas
        ..drawCircle(at, radius + 1.5, Paint()..color = background)
        ..drawCircle(at, radius, Paint()..color = scheme.primary);
      dots.add(Rect.fromCircle(center: at, radius: radius));
    }
    for (final p in people) {
      final label = names[p.id]!;
      final at = view.toScreen(p.position!);
      final rect = _labelRect(p, at, label.size, screen, dots, taken);
      if (rect == null) continue;
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(1), const Radius.circular(4)),
          Paint()..color = background.withValues(alpha: 0.75));
      label.paint(canvas, rect.topLeft);
      taken.add(rect);
      nameRects[p.id] = rect;
    }
  }

  /// Place libre pour un nom : dessous, dessus, à droite ou à gauche.
  Rect? _labelRect(Person p, Offset at, Size label, Rect screen,
      List<Rect> dots, List<Rect> taken) {
    final r = _radius(p) + 2;
    final w = label.width, h = label.height;
    var x = at.dx - w / 2;
    if (screen.contains(at) && w + 4 < screen.width) {
      x = x.clamp(2.0, screen.width - w - 2);
    }
    final rects = [
      Offset(x, at.dy + r) & label,
      Offset(x, at.dy - r - h) & label,
      // Jamais de nom coupé par le bord de l'écran.
      if (at.dx + r + w + 4 < screen.width)
        Offset(at.dx + r + 2, at.dy - h / 2) & label,
      if (at.dx - r - w - 4 > 0) Offset(at.dx - r - 2 - w, at.dy - h / 2) & label,
    ];
    bool free(Rect rect, List<Rect> others) =>
        !others.any((o) => o.overlaps(rect.deflate(1)));
    for (final rect in rects) {
      if (free(rect, taken) && free(rect, dots)) return rect;
    }
    // Un personnage central reste nommé, quitte à mordre sur un point voisin.
    if (graph.degreeOf(p) >= _alwaysNamed) {
      for (final rect in rects) {
        if (free(rect, taken)) return rect;
      }
    }
    return null;
  }

  static const int _alwaysNamed = 10;

  double _radius(Person p) =>
      4 + math.min(6.0, math.sqrt(graph.degreeOf(p)) * 1.2);

  @override
  bool shouldRepaint(_CloudPainter old) =>
      old.view != view ||
      old.kinds != kinds ||
      old.names != names ||
      old.scheme != scheme;
}
