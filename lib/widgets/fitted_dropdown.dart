import 'package:flutter/material.dart';

/// Liste déroulante sur toute la largeur disponible, dont le choix rétrécit
/// pour rester lisible en entier (petit écran, grande police).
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
      selectedItemBuilder: (context) => [
        for (final v in items)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label(v), maxLines: 1),
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
