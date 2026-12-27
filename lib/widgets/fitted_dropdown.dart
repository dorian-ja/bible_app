import 'package:flutter/material.dart';

/// Liste déroulante sur toute la largeur disponible.
class FittedDropdown extends StatelessWidget {
  const FittedDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
  });

  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  /// Texte affiché pour une valeur (par défaut, la valeur elle-même).
  final String Function(String value)? label;

  @override
  Widget build(BuildContext context) {
    final label = this.label ?? (v) => v;
    return DropdownButton<String>(
      // Pendant un changement de livre, la valeur peut ne pas encore être
      // dans la liste : éviter l'assertion « value not in items ».
      value: items.contains(value) ? value : null,
      isExpanded: true,
      items: [
        for (final v in items)
          DropdownMenuItem(value: v, child: Text(label(v))),
      ],
      onChanged: onChanged,
    );
  }
}
