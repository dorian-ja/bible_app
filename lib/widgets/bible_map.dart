import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../services/map_service.dart';

/// Cadrage de la carte : point au centre et pixels par degré.
class MapView {
  const MapView(this.center, this.scale);

  /// Cadrage qui montre tous les lieux situés, sans en cacher sous les
  /// boutons, qui prennent [right] pixels à droite.
  factory MapView.fit(Iterable<ChapterPlace> places, Size size,
      {double right = 0}) {
    final points = [
      for (final p in places)
        if (p.place.isLocated) p.place.position,
    ];
    if (points.isEmpty || size.isEmpty) {
      return MapView(project(35.3, 31.8), 90);
    }
    var bounds = Rect.fromPoints(points.first, points.first);
    for (final p in points) {
      bounds = bounds.expandToInclude(Rect.fromPoints(p, p));
    }
    final width = math.max(bounds.width * 1.35, _minSpan);
    final height = math.max(bounds.height * 1.35, _minSpan);
    final scale = math
        .min((size.width - right) / width, size.height / height)
        .clamp(minScale, maxScale);
    return MapView(bounds.center + Offset(right / 2 / scale, 0), scale)
        .clamped();
  }

  static const double _minSpan = 1.4;
  static const double minScale = 5;
  static const double maxScale = 6000;

  final Offset center;
  final double scale;

  MapView clamped() => MapView(
        Offset(center.dx.clamp(-10.0, 60.0), center.dy.clamp(-47.0, -7.0)),
        scale.clamp(minScale, maxScale),
      );

  Offset toScreen(Offset p, Size size) =>
      (p - center) * scale + size.center(Offset.zero);

  Offset toMap(Offset p, Size size) =>
      (p - size.center(Offset.zero)) / scale + center;

  /// Multiplie le zoom en gardant sous [focus] le même endroit.
  MapView zoomed(double factor, Offset focus, Size size) {
    final target = (scale * factor).clamp(minScale, maxScale);
    final anchor = toMap(focus, size);
    return MapView(
      anchor - (focus - size.center(Offset.zero)) / target,
      target,
    ).clamped();
  }

  MapView moved(Offset delta) =>
      MapView(center - delta / scale, scale).clamped();
}

/// Carte des lieux d'un chapitre. Sans [onSelect], c'est une simple image.
class BibleMap extends StatefulWidget {
  const BibleMap({
    super.key,
    required this.base,
    required this.places,
    this.selected,
    this.onSelect,
  });

  final MapBase base;
  final List<ChapterPlace> places;
  final ChapterPlace? selected;
  final ValueChanged<ChapterPlace?>? onSelect;

  @override
  State<BibleMap> createState() => _BibleMapState();
}

class _BibleMapState extends State<BibleMap> {
  static const double _tapRadius = 28;
  static const double _buttonsWidth = 60;

  MapView? _view;
  Size _size = Size.zero;
  double _gestureScale = 1;
  Map<int, TextPainter> _labels = const {};
  List<MapPlace> _landmarks = const [];

  bool get _interactive => widget.onSelect != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _buildLabels();
  }

  @override
  void didUpdateWidget(BibleMap old) {
    super.didUpdateWidget(old);
    if (old.places != widget.places || old.base != widget.base) {
      _view = null;
      _buildLabels();
    }
    final place = widget.selected?.place;
    if (widget.selected != old.selected && place != null && place.isLocated) {
      _showSelected(place);
    }
  }

  @override
  void dispose() {
    _clearLabels();
    super.dispose();
  }

  void _clearLabels() {
    for (final label in _labels.values) {
      label.dispose();
    }
    _labels = const {};
  }

  void _buildLabels() {
    _clearLabels();
    final colors = _MapColors.of(context);
    final font = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: 1, maxScaleFactor: 1.6);
    final places = [
      for (final p in widget.places)
        if (p.place.isLocated) p.place,
    ];
    // Un repère d'orientation s'efface devant un lieu du chapitre.
    _landmarks = [
      for (final l in widget.base.landmarks)
        if (!places.any((p) =>
            p.name.toLowerCase().contains(l.name.toLowerCase()) ||
            (p.position - l.position).distance < 0.12))
          l,
    ];
    TextPainter label(MapPlace place, {bool landmark = false}) => TextPainter(
          text: TextSpan(
            text: _labelOf(place),
            style: font
                .merge(colors.labelStyle(place.kind, landmark: landmark)),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
    _labels = {
      for (final p in places) p.id: label(p),
      for (final l in _landmarks) l.id: label(l, landmark: true),
    };
  }

  /// Une région n'a pas de repère creux : le doute s'écrit dans son nom.
  static String _labelOf(MapPlace place) {
    final hasMarker =
        place.kind == PlaceKind.point || place.kind == PlaceKind.mountain;
    return !hasMarker && place.certainty == PlaceCertainty.debated
        ? '${place.name} ?'
        : place.name;
  }

  /// Amène à l'écran un lieu choisi dans la liste.
  void _showSelected(MapPlace place) {
    final view = _view;
    if (view == null || _size.isEmpty) return;
    final visible = (Offset.zero & _size).deflate(40);
    if (!visible.contains(view.toScreen(place.position, _size))) {
      _view = MapView(place.position, view.scale).clamped();
    }
  }

  void _zoom(double factor) => setState(() => _view =
      _view?.zoomed(factor, _size.center(Offset.zero), _size));

  void _onTap(TapUpDetails details) {
    final view = _view;
    if (view == null) return;
    ChapterPlace? nearest;
    var best = _tapRadius;
    for (final p in widget.places) {
      if (!p.place.isLocated) continue;
      final d =
          (view.toScreen(p.place.position, _size) - details.localPosition)
              .distance;
      if (d < best) {
        best = d;
        nearest = p;
      }
    }
    widget.onSelect!(nearest);
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final factor = details.scale / _gestureScale;
    _gestureScale = details.scale;
    setState(() => _view = _view
        ?.moved(details.focalPointDelta)
        .zoomed(factor, details.localFocalPoint, _size));
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    setState(() => _view = _view?.zoomed(
        math.exp(-event.scrollDelta.dy / 300), event.localPosition, _size));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (size != _size) {
        _size = size;
        _view = null;
      }
      final view = _view ??= MapView.fit(widget.places, size,
          right: _interactive ? _buttonsWidth : 0);
      final map = RepaintBoundary(
        child: CustomPaint(
          size: size,
          painter: _MapPainter(
            base: widget.base,
            places: widget.places,
            landmarks: _landmarks,
            labels: _labels,
            view: view,
            colors: _MapColors.of(context),
            selected: widget.selected?.place.id,
          ),
        ),
      );
      if (!_interactive) return ClipRect(child: ExcludeSemantics(child: map));
      return ClipRect(
        child: Stack(
          children: [
            Listener(
              onPointerSignal: _onPointerSignal,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTapUp: _onTap,
                onScaleStart: (_) => _gestureScale = 1,
                onScaleUpdate: _onScaleUpdate,
                child: map,
              ),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: Column(
                children: [
                  _MapButton(Icons.add, 'Zoomer', () => _zoom(1.6)),
                  _MapButton(Icons.remove, 'Dézoomer', () => _zoom(1 / 1.6)),
                  _MapButton(Icons.center_focus_strong_outlined, 'Tout voir',
                      () => setState(() => _view = null)),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton(this.icon, this.tooltip, this.onPressed);

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: colors.surface.withValues(alpha: 0.9),
        foregroundColor: colors.onSurface,
      ),
    );
  }
}

class _MapColors {
  const _MapColors({
    required this.sea,
    required this.land,
    required this.coast,
    required this.river,
    required this.marker,
    required this.text,
    required this.regionText,
    required this.waterText,
  });

  static const _MapColors light = _MapColors(
    sea: Color(0xFFC7DAE5),
    land: Color(0xFFF6EDDC),
    coast: Color(0xFF9A8A78),
    river: Color(0xFF7BA6BF),
    marker: Color(0xFF8E3B2E),
    text: Color(0xFF2B1D18),
    regionText: Color(0xFF6D5446),
    waterText: Color(0xFF2F5F7A),
  );

  static const _MapColors dark = _MapColors(
    sea: Color(0xFF1D2A33),
    land: Color(0xFF3A322B),
    coast: Color(0xFF7D6F62),
    river: Color(0xFF5C8CA8),
    marker: Color(0xFFFFB59F),
    text: Color(0xFFF5E9E1),
    regionText: Color(0xFFD3BFB1),
    waterText: Color(0xFFA9D2E8),
  );

  static _MapColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color sea;
  final Color land;
  final Color coast;
  final Color river;
  final Color marker;
  final Color text;
  final Color regionText;
  final Color waterText;

  TextStyle labelStyle(PlaceKind kind, {bool landmark = false}) {
    final halo = [Shadow(color: land, blurRadius: 3), Shadow(color: land, blurRadius: 3)];
    return switch (kind) {
      PlaceKind.point when landmark => TextStyle(
          color: regionText,
          fontSize: 11,
          fontWeight: FontWeight.w400,
          shadows: halo,
        ),
      PlaceKind.region => TextStyle(
          color: regionText,
          fontSize: 13,
          fontStyle: FontStyle.italic,
          letterSpacing: 1,
          shadows: halo,
        ),
      PlaceKind.water => TextStyle(
          color: waterText,
          fontSize: 12,
          fontStyle: FontStyle.italic,
          shadows: halo,
        ),
      _ => TextStyle(
          color: text,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          shadows: halo,
        ),
    };
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.base,
    required this.places,
    required this.landmarks,
    required this.labels,
    required this.view,
    required this.colors,
    required this.selected,
  });

  final MapBase base;
  final List<ChapterPlace> places;
  final List<MapPlace> landmarks;
  final Map<int, TextPainter> labels;
  final MapView view;
  final _MapColors colors;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.sea);
    _paintBase(canvas, size);

    // Le lieu choisi d'abord, puis les plus cités : leur nom passe en premier.
    final sorted = [
      for (final p in places)
        if (p.place.isLocated) p,
    ]..sort((a, b) {
        if (a.place.id == selected) return -1;
        if (b.place.id == selected) return 1;
        return b.verses.length.compareTo(a.verses.length);
      });

    final taken = <Rect>[];
    for (final p in sorted) {
      if (_hasMarker(p.place)) {
        taken.add(Rect.fromCircle(
            center: view.toScreen(p.place.position, size), radius: 4));
      }
    }
    for (final p in sorted.reversed) {
      if (_hasMarker(p.place)) _paintMarker(canvas, size, p.place);
    }
    for (final p in sorted) {
      _paintLabel(canvas, size, p.place, taken);
    }
    for (final l in landmarks) {
      final named = _paintLabel(canvas, size, l, taken);
      if (named && _hasMarker(l)) {
        canvas.drawCircle(view.toScreen(l.position, size), 2,
            Paint()..color = colors.regionText);
      }
    }
  }

  static bool _hasMarker(MapPlace place) =>
      place.kind == PlaceKind.point || place.kind == PlaceKind.mountain;

  void _paintBase(Canvas canvas, Size size) {
    final origin = view.toScreen(Offset.zero, size);
    final hairline = 1 / view.scale;
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..scale(view.scale);
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hairline;
    canvas
      ..drawPath(base.land, fill..color = colors.land)
      ..drawPath(base.land, line..color = colors.coast)
      ..drawPath(
          base.rivers,
          line
            ..color = colors.river
            ..strokeWidth = hairline * 1.5)
      ..drawPath(base.lakes, fill..color = colors.sea)
      ..drawPath(
          base.lakes,
          line
            ..color = colors.coast
            ..strokeWidth = hairline)
      ..restore();
  }

  void _paintMarker(Canvas canvas, Size size, MapPlace place) {
    final at = view.toScreen(place.position, size);
    final isSelected = place.id == selected;
    final radius = isSelected ? 6.5 : 4.5;
    final shape = Path();
    if (place.kind == PlaceKind.mountain) {
      shape
        ..moveTo(at.dx, at.dy - radius * 1.2)
        ..lineTo(at.dx + radius * 1.2, at.dy + radius)
        ..lineTo(at.dx - radius * 1.2, at.dy + radius)
        ..close();
    } else {
      shape.addOval(Rect.fromCircle(center: at, radius: radius));
    }
    final established = place.certainty == PlaceCertainty.established;
    canvas
      ..drawPath(shape, Paint()..color = established ? colors.marker : colors.land)
      ..drawPath(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSelected ? 2.5 : 1.6
            ..color = colors.marker);
  }

  /// Écrit le nom s'il reste de la place, et dit s'il l'a fait.
  bool _paintLabel(
      Canvas canvas, Size size, MapPlace place, List<Rect> taken) {
    final label = labels[place.id];
    if (label == null) return false;
    final at = view.toScreen(place.position, size);
    if (!(Offset.zero & size).inflate(60).contains(at)) return false;
    final w = label.width, h = label.height;
    final spots = _hasMarker(place)
        ? [
            Offset(at.dx + 8, at.dy - h / 2),
            Offset(at.dx - 8 - w, at.dy - h / 2),
            Offset(at.dx - w / 2, at.dy - 8 - h),
            Offset(at.dx - w / 2, at.dy + 8),
          ]
        : [Offset(at.dx - w / 2, at.dy - h / 2)];
    bool free(Offset spot) {
      final rect = (spot & Size(w, h)).deflate(1);
      return !taken.any((r) => r.overlaps(rect));
    }

    final screen = Offset.zero & size;
    bool inside(Offset spot) =>
        screen.contains(spot) && screen.contains(spot + Offset(w, h));
    final open = spots.where(free);
    final spot = open.where(inside).firstOrNull ??
        open.firstOrNull ??
        (place.id == selected ? spots.first : null);
    if (spot == null) return false;
    label.paint(canvas, spot);
    taken.add(spot & Size(w, h));
    return true;
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.view != view ||
      old.selected != selected ||
      old.places != places ||
      old.landmarks != landmarks ||
      old.labels != labels ||
      old.colors != colors;
}
