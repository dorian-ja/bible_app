import 'package:bible_app/services/context_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vérifie qu'un texte est affiché en entier, sur une seule ligne.
void expectTextNotCut(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)));
  expect(paragraph.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(paragraph.size.width + 0.5));
}

ContextNote contextNote(int c, int v, int c2, int v2,
        {String type = 'Lieu', List<String> text = const ['Texte.']}) =>
    ContextNote(
      startChapter: c,
      startVerse: v,
      endChapter: c2,
      endVerse: v2,
      type: type,
      text: text,
    );

const contextIntro = [
  ContextSection(title: 'Cadre historique', text: ['Le cadre du livre.']),
  ContextSection(title: 'Auteur', text: ['Discuté.', 'Peut-être inconnu.']),
];

final genesis = BookContext(book: 'Genèse', intro: contextIntro, notes: [
  contextNote(10, 2, 10, 32, type: 'Époque', text: ['Les peuples.']),
  contextNote(10, 4, 10, 4, text: ['Rhodes est une île.', 'Tarsis est loin.']),
  contextNote(10, 10, 10, 10, type: 'Pouvoir', text: ['Babylone.']),
  contextNote(11, 3, 11, 3, type: 'Objet', text: ['La brique.']),
]);

final psalms = BookContext(book: 'Psaume', intro: contextIntro, notes: [
  contextNote(120, 1, 134, 3, type: 'Coutume', text: ['Les pèlerinages.']),
]);
