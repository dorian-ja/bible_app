import 'package:flutter/material.dart';

import '../services/context_service.dart';
import 'context_sheet.dart';

/// Bouton qui ouvre le contexte du chapitre affiché.
///
/// Il reste invisible tant que le livre n'a pas de contexte.
class ContextButton extends StatefulWidget {
  const ContextButton({
    super.key,
    required this.book,
    required this.chapter,
    this.onLoaded,
    this.service,
  });

  final String? book;
  final int? chapter;

  /// Appelé avec le contexte du livre affiché, ou `null` s'il n'en a pas.
  final ValueChanged<BookContext?>? onLoaded;
  final ContextService? service;

  @override
  State<ContextButton> createState() => _ContextButtonState();
}

class _ContextButtonState extends State<ContextButton> {
  BookContext? _data;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ContextButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bookChanged = oldWidget.book != widget.book;
    if (bookChanged) _data = null;
    // Sur le web, une coupure du réseau peut faire rater la lecture :
    // réessayer au changement de chapitre.
    if (bookChanged || (_failed && oldWidget.chapter != widget.chapter)) {
      _load();
    }
  }

  Future<void> _load() async {
    final book = widget.book;
    _failed = false;
    if (book == null) return;
    BookContext? data;
    var failed = false;
    try {
      data = await (widget.service ?? ContextService.instance).load(book);
    } catch (e) {
      // Le contexte est un complément : son absence ne gêne pas la lecture.
      failed = true;
      debugPrint('Contexte illisible pour $book : $e');
    }
    // Le livre a pu changer pendant le chargement.
    if (!mounted || widget.book != book) return;
    _failed = failed;
    setState(() => _data = data);
    widget.onLoaded?.call(data);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final chapter = widget.chapter;
    if (data == null) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.public),
      tooltip: 'Contexte historique et géographique',
      onPressed: chapter == null
          ? null
          : () => showContextSheet(context, data: data, chapter: chapter),
    );
  }
}
