import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/seed.dart';
import 'package:alkitab_pwa/core/utils/verse_id.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ContentDb db;

  setUp(() async {
    db = ContentDb(DatabaseConnection(NativeDatabase.memory()));
    await SeedService.seedContent(db);
  });

  tearDown(() => db.close());

  test('verse id stabil', () {
    expect(verseId(1, 1, 1), 1001001);
    expect(verseId(43, 3, 16), 43003016);
  });

  test('seed mengisi Kejadian 1', () async {
    final rows = await db.chapterVerses(1, 1);
    expect(rows.length, 5);
    expect(
      rows.first.verseText,
      'Pada mulanya Allah menciptakan langit dan bumi.',
    );
  });

  test('seed mengisi 66 kitab', () async {
    final books = await db.allBooks();
    expect(books.length, 66);
    expect(books.first.name, 'Kejadian');
    expect(books.last.name, 'Wahyu');
  });

  test('cari terang lewat text', () async {
    final hits = await db.searchVerses('terang');
    expect(hits.length, greaterThanOrEqualTo(3));
  });

  test('cari judul perikop hanya di ayat pembuka', () async {
    final hits = await db.searchVerses('gembalaku');
    expect(hits.length, 1);
    expect(hits.single.bookId, 19);
    expect(hits.single.chapter, 23);
    expect(hits.single.verse, 1);
    expect(hits.single.pericope, 'TUHAN, Gembalaku yang Baik');
  });

  test('translation tersedia', () async {
    final t = await db.translation();
    expect(t?.abbreviation, 'TB');
  });

  test('verseCount menghitung baris verses', () async {
    expect(await db.verseCount(), 14);
  });
}
