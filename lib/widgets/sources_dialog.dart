import 'package:flutter/material.dart';

/// Mentions exigées par la licence des notes de contexte.
const String kContextSources =
    'Notes de contexte : Aquifer Open Study Notes et Aquifer Open Study Notes '
    '(Book Intros), © 2026 Mission Mutual, adaptées de Tyndale Open Study '
    'Notes, © 2023 Tyndale House Publishers.\n\n'
    'Source : https://github.com/BibleAquifer\n\n'
    'Licence CC BY-SA 4.0 : https://creativecommons.org/licenses/by-sa/4.0\n\n'
    'Pour MyOwnBible, les notes ont été sélectionnées, raccourcies et parfois '
    'adaptées, et les introductions des livres résumées. Ces textes restent '
    'sous la même licence.';

Future<void> showSourcesDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sources et licences'),
        scrollable: true,
        content: const SelectableText(kContextSources),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
