import 'package:bible_app/widgets/sources_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('cite les auteurs, la licence et les modifications',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showSourcesDialog(context),
          child: const Text('ouvrir'),
        ),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    for (final mention in [
      'Mission Mutual',
      'Tyndale House Publishers',
      'CC BY-SA 4.0',
      'creativecommons.org/licenses/by-sa/4.0',
      'raccourcies',
      'introductions',
      'https://github.com/BibleAquifer',
      'OpenBible.info',
      'creativecommons.org/licenses/by/4.0',
      'Natural Earth',
      'ACAI Biblical Entity Data',
      'BiblioNexus',
    ]) {
      expect(find.textContaining(mention), findsOneWidget, reason: mention);
    }
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mission Mutual'), findsNothing);
  });
}
