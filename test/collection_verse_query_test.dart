import 'package:alkitab_pwa/app/scope.dart';
import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// ContentDb palsu yang hanya menghitung panggilan `verseById`. Kartu Koleksi
/// seharusnya memakai `versesByIds` (batch) sehingga `verseById` tidak
/// dipanggil per kartu.
class _CountingContentDb extends ContentDb {
  _CountingContentDb() : super(DatabaseConnection(NativeDatabase.memory()));

  int verseByIdCalls = 0;

  @override
  Future<VerseRow?> verseById(int id) async {
    verseByIdCalls++;
    return VerseRow(
      id: id,
      bookId: id ~/ 1000000,
      chapter: (id % 1000000) ~/ 1000,
      verse: id % 1000,
      verseText: 'ayat $id',
      pericope: null,
    );
  }

  @override
  Future<List<VerseRow>> versesByIds(Iterable<int> ids) async {
    return [
      for (final id in ids.toSet())
        VerseRow(
          id: id,
          bookId: id ~/ 1000000,
          chapter: (id % 1000000) ~/ 1000,
          verse: id % 1000,
          verseText: 'ayat $id',
          pericope: null,
        ),
    ];
  }
}

void main() {
  testWidgets('kartu Koleksi tidak memanggil verseById per kartu', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    final counter = _CountingContentDb();
    // Ganti DB baca dengan counter; daftar kitab/posisi sudah dimuat dari DB
    // asli, jadi hanya teks ayat di kartu yang terpengaruh.
    h.deps.bible.db = counter;

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sorotan'));
    await tester.pumpAndSettle();

    // Setelah batching, kartu tidak boleh memicu query verseById per item.
    expect(counter.verseByIdCalls, 0);
  });
}
