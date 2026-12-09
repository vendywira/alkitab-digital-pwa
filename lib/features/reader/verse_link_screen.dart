import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../core/db/book_data.dart';

/// Tujuan tautan berbagi yang dibuka di aplikasi: buka ayat/rentang dari paket
/// lokal (tanpa jaringan) lalu pindah ke tab Baca. `book` berupa slug (`yoh`)
/// atau nomor kanonik (43).
class VerseLinkScreen extends StatefulWidget {
  const VerseLinkScreen({
    super.key,
    required this.book,
    required this.chapter,
    required this.verse,
    this.endVerse,
  });

  final String book;
  final int chapter;
  final int verse;

  /// Ayat akhir bila tautan menunjuk rentang (mis. `/ayat/kej/1/1-3`).
  final int? endVerse;

  @override
  State<VerseLinkScreen> createState() => _VerseLinkScreenState();
}

class _VerseLinkScreenState extends State<VerseLinkScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    final scope = AppScope.of(context);
    final bookId =
        int.tryParse(widget.book) ?? bookOrderFromSlug(widget.book) ?? 0;
    final known = scope.bible.books.any((b) => b.id == bookId);
    if (known && widget.chapter >= 1 && widget.verse >= 1) {
      await scope.bible.openVerse(
        bookId,
        widget.chapter,
        widget.verse,
        endVerse: widget.endVerse,
      );
    }
    if (!mounted) return;
    context.go('/baca');
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
