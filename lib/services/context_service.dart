import 'dart:convert';

import 'package:flutter/services.dart';

/// Note de contexte historique ou géographique sur un passage.
class ContextNote {
  const ContextNote({
    required this.startChapter,
    required this.startVerse,
    required this.endChapter,
    required this.endVerse,
    required this.type,
    required this.text,
  });

  factory ContextNote.fromJson(Map<String, dynamic> json) => ContextNote(
        startChapter: json['c'] as int,
        startVerse: json['v'] as int,
        endChapter: json['c2'] as int,
        endVerse: json['v2'] as int,
        type: json['type'] as String,
        text: (json['text'] as List).cast<String>(),
      );

  /// Au-delà, la note parle du passage entier et non d'un verset précis.
  static const int maxVersesForVerseMenu = 6;

  final int startChapter;
  final int startVerse;
  final int endChapter;
  final int endVerse;

  /// Époque, Lieu, Coutume, Culture, Pouvoir, Objet ou Mesure.
  final String type;
  final List<String> text;

  bool coversChapter(int chapter) =>
      startChapter <= chapter && chapter <= endChapter;

  bool isAboutVerse(int chapter, int verse) =>
      startChapter == chapter &&
      endChapter == chapter &&
      startVerse <= verse &&
      verse <= endVerse &&
      endVerse - startVerse < maxVersesForVerseMenu;
}

/// Rubrique de présentation d'un livre (cadre, auteur, date…).
class ContextSection {
  const ContextSection({required this.title, required this.text});

  factory ContextSection.fromJson(Map<String, dynamic> json) => ContextSection(
        title: json['title'] as String,
        text: (json['text'] as List).cast<String>(),
      );

  final String title;
  final List<String> text;
}

/// Contexte d'un livre : sa présentation et ses notes.
class BookContext {
  const BookContext({
    required this.book,
    required this.intro,
    required this.notes,
  });

  factory BookContext.fromJson(Map<String, dynamic> json) => BookContext(
        book: json['book'] as String,
        intro: [
          for (final s in json['intro'] as List)
            ContextSection.fromJson(s as Map<String, dynamic>),
        ],
        notes: [
          for (final n in json['notes'] as List)
            ContextNote.fromJson(n as Map<String, dynamic>),
        ]..sort(_byPassage),
      );

  final String book;
  final List<ContextSection> intro;
  final List<ContextNote> notes;

  List<ContextNote> notesForChapter(int chapter) =>
      notes.where((n) => n.coversChapter(chapter)).toList();

  List<ContextNote> notesForVerse(int chapter, int verse) =>
      notes.where((n) => n.isAboutVerse(chapter, verse)).toList();

  /// Passage concerné, à afficher au-dessus de la note.
  String referenceOf(ContextNote note) {
    if (note.startChapter != note.endChapter) {
      final label = book == 'Psaume' ? 'Psaumes' : 'Chapitres';
      return '$label ${note.startChapter} à ${note.endChapter}';
    }
    if (note.startVerse == note.endVerse) return 'v. ${note.startVerse}';
    return 'v. ${note.startVerse}–${note.endVerse}';
  }

  static int _byPassage(ContextNote a, ContextNote b) {
    for (final (x, y) in [
      (a.startChapter, b.startChapter),
      (a.startVerse, b.startVerse),
      (a.endChapter, b.endChapter),
      (a.endVerse, b.endVerse),
    ]) {
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }
}

/// Lit les fichiers de contexte livrés avec l'appli (`assets/context/`).
///
/// Pour ajouter un livre : déposer son fichier JSON et le déclarer dans
/// `index.json`, sans modifier le code.
class ContextService {
  ContextService({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static final ContextService instance = ContextService();

  static const String _folder = 'assets/context';

  final AssetBundle _bundle;
  Future<Map<String, dynamic>>? _index;
  final Map<String, Future<BookContext?>> _books = {};

  /// Contexte de [book], ou `null` si ce livre n'en a pas encore.
  Future<BookContext?> load(String book) async {
    try {
      return await (_books[book] ??= _read(book));
    } catch (_) {
      // Ne pas garder une lecture ratée en mémoire : elle pourra être refaite.
      _books.remove(book);
      _index = null;
      rethrow;
    }
  }

  Future<BookContext?> _read(String book) async {
    final index = await (_index ??= _readJson('$_folder/index.json'));
    final file = index[book];
    if (file == null) return null;
    return BookContext.fromJson(await _readJson('$_folder/$file.json'));
  }

  Future<Map<String, dynamic>> _readJson(String path) async =>
      jsonDecode(await _bundle.loadString(path, cache: false))
          as Map<String, dynamic>;
}
