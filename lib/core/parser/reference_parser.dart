import '../db/book_data.dart';
import 'book_aliases.dart';

class VerseRef {
  const VerseRef({
    required this.bookQuery,
    required this.chapter,
    required this.startVerse,
    required this.endVerse,
  });

  /// Alias yang sudah dinormalisasi, mis. `yoh`.
  final String bookQuery;
  final int chapter;
  final int startVerse;

  /// 0 berarti seluruh pasal.
  final int endVerse;

  bool get wholeChapter => endVerse == 0;
}

final _pattern = RegExp(
  r'^(\d?\s?[a-zA-Z-]+)\.?\s+(\d+)(?::(\d+)(?:-(\d+))?)?$',
);

VerseRef? parseReference(String input) {
  final s = input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (s.isEmpty) return null;
  final m = _pattern.firstMatch(s);
  if (m == null) return null;

  final book = m.group(1)!.replaceAll(' ', '');
  if (resolveBookName(book) == null) return null;

  final chapter = int.parse(m.group(2)!);
  if (chapter <= 0) return null;

  final start = m.group(3) == null ? 1 : int.parse(m.group(3)!);
  final end = m.group(4) == null ? start : int.parse(m.group(4)!);
  if (start <= 0) return null;
  if (m.group(3) != null && end < start) return null;

  return VerseRef(
    bookQuery: book,
    chapter: chapter,
    startVerse: start,
    endVerse: m.group(3) == null ? 0 : end,
  );
}

/// Seperti [parseReference], tetapi nama kitab saja ("Yohanes") dianggap
/// pasal 1 ayat 1 — default saat pengguna hanya memilih kitab.
VerseRef? parseReferenceOrBook(String input) {
  final ref = parseReference(input);
  if (ref != null) return ref;
  final s = input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (s.isEmpty) return null;
  if (resolveBookName(s.replaceAll(' ', '')) == null) return null;
  return VerseRef(
    bookQuery: s.replaceAll(' ', ''),
    chapter: 1,
    startVerse: 1,
    endVerse: 1,
  );
}

String? resolveBookName(String query) {
  final k = query.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');
  final alias = bookAliases[k];
  if (alias != null) return alias;
  for (final book in canonBooks) {
    final name = book.name.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');
    if (name == k) return book.name;
  }
  return null;
}

String formatReference(String bookName, int chapter, int start, int end) {
  if (end == 0) return '$bookName $chapter';
  if (end == start) return '$bookName $chapter:$start';
  return '$bookName $chapter:$start–$end';
}
