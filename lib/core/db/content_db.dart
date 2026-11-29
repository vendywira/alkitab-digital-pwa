import 'package:drift/drift.dart';

part 'content_db.g.dart';

@DataClassName('TranslationRow')
class Translations extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get abbreviation => text()();
  TextColumn get language => text()();
  IntColumn get version => integer()();
  TextColumn get lastUpdated => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BookRow')
class Books extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get testament => text()();
  IntColumn get orderNo => integer()();
  IntColumn get chapterCount => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('VerseRow')
class Verses extends Table {
  IntColumn get id => integer()();
  IntColumn get bookId => integer()();
  IntColumn get chapter => integer()();
  IntColumn get verse => integer()();
  TextColumn get verseText => text().named('text')();

  /// Judul perikop yang memuat ayat ini; null hanya untuk Kid 1:1.
  TextColumn get pericope => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// `alkitab_content.db` — read-only saat runtime. Hanya query SELECT di kelas ini.
@DriftDatabase(tables: [Translations, Books, Verses])
class ContentDb extends _$ContentDb {
  ContentDb(super.e);

  /// Naikkan angka ini (dan `PRAGMA user_version` di backend) kalau skema
  /// berubah; klien menolak paket dengan versi skema lain.
  static const int contentSchemaVersion = 2;

  @override
  int get schemaVersion => contentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_verses_lookup '
        'ON verses (book_id, chapter, verse)',
      );
    },
  );

  Future<List<BookRow>> allBooks() =>
      (select(books)..orderBy([(b) => OrderingTerm.asc(b.orderNo)])).get();

  Future<BookRow?> book(int id) =>
      (select(books)..where((b) => b.id.equals(id))).getSingleOrNull();

  Future<VerseRow?> verseById(int id) =>
      (select(verses)..where((v) => v.id.equals(id))).getSingleOrNull();

  Future<int> verseCount() async {
    final row = await customSelect(
      'SELECT COUNT(*) AS c FROM verses',
    ).getSingle();
    return row.read<int>('c');
  }

  Future<List<VerseRow>> versesBetween(int startId, int endId) =>
      (select(verses)
            ..where((v) => v.id.isBetweenValues(startId, endId))
            ..orderBy([(v) => OrderingTerm.asc(v.id)]))
          .get();

  /// Wajib lewat `idx_verses_lookup` (book_id, chapter, verse).
  Future<List<VerseRow>> chapterVerses(int bookId, int chapter) =>
      (select(verses)
            ..where((v) => v.bookId.equals(bookId) & v.chapter.equals(chapter))
            ..orderBy([(v) => OrderingTerm.asc(v.verse)]))
          .get();

  /// Cocokkan teks ayat DAN judul perikop. Judul perikop hanya menghasilkan
  /// satu baris (ayat pembuka perikop), bukan seluruh ayat dalam perikop.
  Future<List<VerseRow>> searchVerses(String query, {int limit = 50}) async {
    final q = '%${query.replaceAll('%', '')}%';
    final rows = await customSelect(
      '''
      SELECT v.* FROM verses v
      WHERE v.text LIKE ?
         OR (v.pericope LIKE ?
             AND (v.verse = 1 OR (
               SELECT p.pericope FROM verses p
               WHERE p.book_id = v.book_id AND p.chapter = v.chapter
                 AND p.verse = v.verse - 1
             ) IS NOT v.pericope))
      ORDER BY v.book_id, v.chapter, v.verse
      LIMIT ?
      ''',
      variables: [Variable(q), Variable(q), Variable(limit)],
      readsFrom: {verses},
    ).get();
    return [
      for (final r in rows)
        VerseRow(
          id: r.read<int>('id'),
          bookId: r.read<int>('book_id'),
          chapter: r.read<int>('chapter'),
          verse: r.read<int>('verse'),
          verseText: r.read<String>('text'),
          pericope: r.readNullable<String>('pericope'),
        ),
    ];
  }

  Future<TranslationRow?> translation() =>
      select(translations).getSingleOrNull();
}
