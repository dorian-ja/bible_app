import 'package:flutter/material.dart';

import '../services/people_service.dart';

extension LinkKindStyle on LinkKind {
  String get label => switch (this) {
        LinkKind.family => 'Famille',
        LinkKind.alliance => 'Alliance',
        LinkKind.conflict => 'Conflit',
      };

  Color color(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (this) {
      LinkKind.family =>
        dark ? const Color(0xFF8DB9E8) : const Color(0xFF2E6298),
      LinkKind.alliance =>
        dark ? const Color(0xFF8FCB9B) : const Color(0xFF2F7A46),
      LinkKind.conflict =>
        dark ? const Color(0xFFF09A8C) : const Color(0xFFB8392B),
    };
  }
}

/// Trait d'un lien ; un conflit est en pointillé, pour ne pas dépendre de la
/// seule couleur.
void paintLink(Canvas canvas, Offset a, Offset b, LinkKind kind, Paint paint) {
  if (kind != LinkKind.conflict) {
    canvas.drawLine(a, b, paint);
    return;
  }
  const dash = 5.0, gap = 4.0;
  final length = (b - a).distance;
  if (length == 0) return;
  final step = (b - a) / length;
  for (var d = 0.0; d < length; d += dash + gap) {
    canvas.drawLine(
        a + step * d, a + step * (d + dash > length ? length : d + dash), paint);
  }
}
