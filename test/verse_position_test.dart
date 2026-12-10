import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/features/reader/verse_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<VerseRow> rows(int count) => [
    for (var i = 1; i <= count; i++)
      VerseRow(
        id: 40005000 + i,
        bookId: 40,
        chapter: 5,
        verse: i,
        verseText: 'Ayat $i. ' * 20,
      ),
  ];

  testWidgets('fokus ke ayat jauh tidak menyimpan posisi ayat pertama', (
    tester,
  ) async {
    final saved = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VerseList(
            verses: rows(120),
            highlightColorOf: (_) => null,
            isSelected: (_) => false,
            onTapVerse: (_) {},
            focusVerse: 80,
            focusChapter: 5,
            focusBookId: 40,
            focusToken: 1,
            onReadingPosition: (_, _, v) => saved.add(v),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    debugPrint('saved after focus: $saved');
    expect(saved, isNotEmpty);
    expect(saved.last, 80);
  });

  testWidgets('gulir manual menyimpan ayat teratas yang terlihat', (
    tester,
  ) async {
    final saved = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VerseList(
            verses: rows(120),
            highlightColorOf: (_) => null,
            isSelected: (_) => false,
            onTapVerse: (_) {},
            onReadingPosition: (_, _, v) => saved.add(v),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final pos = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    debugPrint('offset=${pos.pixels} max=${pos.maxScrollExtent}');
    debugPrint('saved after drag: $saved');
    expect(saved.last, greaterThan(10));
  });
}
