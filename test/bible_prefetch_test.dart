import 'dart:async';

import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/seed.dart';
import 'package:alkitab_pwa/features/reader/bible_store.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// ContentDb yang bisa menahan query per pasal, untuk mensimulasikan guliran
/// cepat saat query pasal sebelumnya belum selesai.
class _GatedContentDb extends ContentDb {
  _GatedContentDb(super.e);

  final List<String> queries = [];
  final Map<String, Completer<void>> gates = {};
  int bookQueries = 0;

  @override
  Future<List<BookRow>> allBooks() {
    bookQueries++;
    return super.allBooks();
  }

  @override
  Future<List<VerseRow>> chapterVerses(int bookId, int chapter) async {
    final key = '$bookId:$chapter';
    queries.add(key);
    final gate = gates[key];
    if (gate != null) await gate.future;
    return super.chapterVerses(bookId, chapter);
  }
}

Future<_GatedContentDb> _seededGatedDb() async {
  final db = _GatedContentDb(DatabaseConnection(NativeDatabase.memory()));
  addTearDown(db.close);
  await SeedService.seedContent(db);
  await db
      .into(db.verses)
      .insert(
        VersesCompanion.insert(
          id: const Value(1002001),
          bookId: 1,
          chapter: 2,
          verse: 1,
          verseText: 'Ayat pasal dua.',
        ),
      );
  await db
      .into(db.verses)
      .insert(
        VersesCompanion.insert(
          id: const Value(1003001),
          bookId: 1,
          chapter: 3,
          verse: 1,
          verseText: 'Ayat pasal tiga.',
        ),
      );
  return db;
}

void main() {
  late ContentDb db;

  setUp(() async {
    db = ContentDb(DatabaseConnection(NativeDatabase.memory()));
    await SeedService.seedContent(db);
  });

  tearDown(() => db.close());

  test('pasal tetangga di-prefetch dan dipakai saat pindah pasal', () async {
    await db
        .into(db.verses)
        .insert(
          VersesCompanion.insert(
            id: const Value(1002001),
            bookId: 1,
            chapter: 2,
            verse: 1,
            verseText: 'Ayat lama pasal dua.',
          ),
        );

    final bible = BibleStore(db);
    await bible.load();
    // Pastikan prefetch dari load() (dan tetangga pasal 1) selesai.
    await bible.prefetchNeighbors();

    // Ayat baru setelah prefetch tidak boleh ikut tampil: open() memakai cache.
    await db
        .into(db.verses)
        .insert(
          VersesCompanion.insert(
            id: const Value(1002002),
            bookId: 1,
            chapter: 2,
            verse: 2,
            verseText: 'Ayat baru setelah prefetch.',
          ),
        );

    await bible.open(1, 2);

    expect(bible.bookId, 1);
    expect(bible.chapter, 2);
    expect(bible.verses.map((v) => v.verseText), ['Ayat lama pasal dua.']);
  });

  test('pasal tanpa cache dimuat dari DB seperti biasa', () async {
    final bible = BibleStore(db);
    await bible.load();

    await bible.open(43, 3);

    expect(bible.chapter, 3);
    expect(bible.verses, isNotEmpty);
    expect(
      bible.verses.map((v) => v.verseText).join(' '),
      contains('Karena begitu besar kasih Allah'),
    );
  });

  test('load memakai daftar kitab awal, tanpa query ulang', () async {
    final gated = await _seededGatedDb();
    final rows = await gated.allBooks();
    gated
      ..bookQueries = 0
      ..queries.clear();

    final bible = BibleStore(gated);
    await bible.loadInitial(rows, openBookId: 1, openChapter: 2);

    expect(gated.bookQueries, 0);
    expect(bible.bookId, 1);
    expect(bible.chapter, 2);
    expect(gated.queries.where((q) => q == '1:2'), hasLength(1));
  });

  test('pulihkan posisi tidak query ulang pasal yang sudah dimuat', () async {
    final gated = await _seededGatedDb();
    final rows = await gated.allBooks();
    final bible = BibleStore(gated);
    await bible.loadInitial(rows, openBookId: 1, openChapter: 2);

    gated.queries.clear();
    await bible.reopenAt(1, 2, 1);

    expect(gated.queries, isNot(contains('1:2')));
    expect(bible.chapter, 2);
    expect(bible.focusVerse, 1);
    expect(bible.verses.first.chapter, 1);
  });

  test('buka pasal dari cache tidak menunggu query DB', () async {
    final gated = await _seededGatedDb();
    final bible = BibleStore(gated);
    await bible.load();
    await bible.prefetchNeighbors();

    gated.queries.clear();
    final opening = bible.open(1, 2);

    // Cache dipakai secara sinkron: pasal langsung berganti, tanpa query 1:2.
    expect(bible.chapter, 2);
    expect(bible.verses.map((v) => v.verseText), ['Ayat pasal dua.']);
    expect(gated.queries, isNot(contains('1:2')));

    await opening;
  });

  test('geser cepat: hasil query lama tidak menimpa pasal terakhir', () async {
    final gated = await _seededGatedDb();
    final bible = BibleStore(gated);
    await bible.load();
    await bible.prefetchNeighbors();

    // Pasal 3 ditahan supaya bisa "ditinggalkan" sebelum query selesai.
    final gate = Completer<void>();
    gated.gates['1:3'] = gate;

    final toChapter3 = bible.open(1, 3);
    final backToChapter2 = bible.open(1, 2);
    await backToChapter2;

    expect(bible.chapter, 2);
    expect(bible.verses.map((v) => v.verseText), ['Ayat pasal dua.']);

    // Query pasal 3 baru selesai sekarang; hasilnya harus diabaikan.
    gate.complete();
    await toChapter3;
    await Future<void>.delayed(Duration.zero);

    expect(bible.chapter, 2);
    expect(bible.bookId, 1);
    expect(bible.verses.map((v) => v.verseText), ['Ayat pasal dua.']);
    expect(bible.isLoading, isFalse);
  });
}
