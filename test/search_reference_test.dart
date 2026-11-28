import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('cari referensi ayat lalu buka di layar Baca', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Kej 1:2');
    await tester.pumpAndSettle();

    expect(find.text('Referensi'), findsOneWidget);
    expect(find.text('Kejadian 1:2'), findsOneWidget);
    expect(find.textContaining('hasil untuk'), findsOneWidget);

    await tester.tap(find.byKey(const Key('search-reference')));
    await tester.pumpAndSettle();

    expect(h.deps.bible.rangeStart, 2);
    expect(h.deps.bible.rangeEnd, 2);
    expect(find.text('Kejadian 1'), findsOneWidget);
  });

  testWidgets('ketuk hasil ayat membawa ayat itu ke paling atas', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'terang');
    await tester.pumpAndSettle();

    final target = h.deps.bible.searchResults.last;
    final card = find.byKey(Key('search-verse-${target.id}'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    expect(h.deps.bible.focusVerse, target.verse);
    expect(h.deps.bible.rangeStart, target.verse);
  });

  testWidgets('nama kitab sebagian muncul di daftar referensi', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'samuel');
    await tester.pumpAndSettle();

    expect(find.text('Referensi'), findsOneWidget);
    expect(find.text('1 Samuel'), findsOneWidget);
    expect(find.text('2 Samuel'), findsOneWidget);

    expect(find.text('Buka pasal 1 ayat 1'), findsNWidgets(2));

    // Mengetuk nama kitab saja langsung membuka pasal 1 ayat 1.
    await tester.tap(find.byKey(const Key('search-book-9')));
    await tester.pumpAndSettle();

    expect(h.deps.bible.bookId, 9);
    expect(h.deps.bible.chapter, 1);
    expect(h.deps.bible.focusVerse, 1);
  });

  testWidgets('nama kitab + angka membuka pasal yang diminta', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'samuel 2');
    await tester.pumpAndSettle();

    expect(find.text('Lengkapi ayat'), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('search-book-10')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller!.text, '2 Samuel 2');
    expect(find.text('2 Samuel 2'), findsWidgets);

    await tester.tap(find.byKey(const Key('search-reference')));
    await tester.pumpAndSettle();

    expect(h.deps.bible.bookId, 10);
    expect(h.deps.bible.chapter, 2);
  });

  testWidgets('referensi persis tetap satu kartu, tanpa saran kitab', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '1 samuel 2');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('search-reference')), findsOneWidget);
    expect(find.text('1 Samuel 2'), findsOneWidget);
    expect(find.byKey(const Key('search-book-9')), findsNothing);
  });

  testWidgets('cari nama pasal tanpa ayat membuka seluruh pasal', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Kejadian 2');
    await tester.pumpAndSettle();

    expect(find.text('Kejadian 2'), findsWidgets);
    expect(find.text('Buka seluruh pasal'), findsOneWidget);

    await tester.tap(find.byKey(const Key('search-reference')));
    await tester.pumpAndSettle();

    expect(h.deps.bible.chapter, 2);
    expect(find.text('Kejadian 2'), findsWidgets);
  });
}
