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
  static const int contentSchemaVersion = 3;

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
      await customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS verses_fts '
        'USING fts5(text, pericope, content=\'verses\', content_rowid=\'id\')',
      );
    },
    onUpgrade: (m, from, to) async {
      if (from < 3) {
        await customStatement(
          'CREATE VIRTUAL TABLE IF NOT EXISTS verses_fts '
          'USING fts5(text, pericope, content=\'verses\', content_rowid=\'id\')',
        );
      }
    },
  );

  Future<List<BookRow>> allBooks() =>
      (select(books)..orderBy([(b) => OrderingTerm.asc(b.orderNo)])).get();

  Future<BookRow?> book(int id) =>
      (select(books)..where((b) => b.id.equals(id))).getSingleOrNull();

  /// Cache per instance: DB konten read-only, jadi baris ayat tidak berubah
  /// sepanjang sesi. Mencegah query berulang untuk ayat yang sama (N+1 pada
  /// kartu Koleksi, referensi, dsb.).
  final Map<int, VerseRow?> _verseByIdCache = <int, VerseRow?>{};

  Future<VerseRow?> verseById(int id) async {
    if (_verseByIdCache.containsKey(id)) return _verseByIdCache[id];
    final row = await (select(verses)..where((v) => v.id.equals(id)))
        .getSingleOrNull();
    _verseByIdCache[id] = row;
    return row;
  }

  /// Ambil banyak ayat sekaligus (satu query) dan isi cache. Dipakai kartu
  /// Koleksi/search supaya tidak ada query per kartu.
  Future<List<VerseRow>> versesByIds(Iterable<int> ids) async {
    final unique = <int>{...ids}.toList(growable: false);
    if (unique.isEmpty) return const <VerseRow>[];
    final missing = unique.where((id) => !_verseByIdCache.containsKey(id)).toList();
    if (missing.isNotEmpty) {
      final rows = await (select(verses)..where((v) => v.id.isIn(missing))).get();
      for (final r in rows) {
        _verseByIdCache[r.id] = r;
      }
      for (final id in missing) {
        _verseByIdCache.putIfAbsent(id, () => null);
      }
    }
    return [
      for (final id in unique)
        if (_verseByIdCache[id] != null) _verseByIdCache[id]!,
    ];
  }

  Future<int> verseCount() async {
    final row = await customSelect(
      'SELECT COUNT(*) AS c FROM verses',
    ).getSingle();
    return row.read<int>('c');
  }

  /// Cache rentang ayat per pasangan (start,end). DB konten read-only, jadi
  /// hasilnya stabil; menghindari query ulang saat `NoteReferenceCard` rebuild.
  final Map<String, List<VerseRow>> _versesBetweenCache =
      <String, List<VerseRow>>{};

  Future<List<VerseRow>> versesBetween(int startId, int endId) async {
    final key = '$startId:$endId';
    final cached = _versesBetweenCache[key];
    if (cached != null) return cached;
    final rows =
        await (select(verses)
              ..where((v) => v.id.isBetweenValues(startId, endId))
              ..orderBy([(v) => OrderingTerm.asc(v.id)]))
            .get();
    _versesBetweenCache[key] = rows;
    for (final r in rows) {
      _verseByIdCache[r.id] = r;
    }
    return rows;
  }

  /// Wajib lewat `idx_verses_lookup` (book_id, chapter, verse).
  Future<List<VerseRow>> chapterVerses(int bookId, int chapter) =>
      (select(verses)
            ..where((v) => v.bookId.equals(bookId) & v.chapter.equals(chapter))
            ..orderBy([(v) => OrderingTerm.asc(v.verse)]))
          .get();

  /// Cocokkan teks ayat DAN judul perikop. Judul perikop hanya menghasilkan
  /// satu baris (ayat pembuka perikop), bukan seluruh ayat dalam perikop.
  Future<List<VerseRow>> searchVerses(String query, {int limit = 50}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final like = '%${trimmed.replaceAll('%', '')}%';
    final pericopeOpening =
        '(v.verse = 1 OR (SELECT p.pericope FROM verses p '
        'WHERE p.book_id = v.book_id AND p.chapter = v.chapter '
        'AND p.verse = v.verse - 1) IS NOT v.pericope)';

    // Pakai FTS5 kalau tabel tersedia (DB konten v3). Fallback ke LIKE untuk
    // DB lama/seed yang belum punya indeks FTS.
    if (await _hasVersesFts()) {
      final phrase = '"${trimmed.replaceAll('"', '""')}"';
      final rows = await customSelect(
        '''
        SELECT v.* FROM verses v
        WHERE v.id IN (
          SELECT rowid FROM verses_fts WHERE verses_fts MATCH ?
        )
          AND (v.text LIKE ?
               OR (v.pericope LIKE ? AND $pericopeOpening))
        ORDER BY v.book_id, v.chapter, v.verse
        LIMIT ?
        ''',
        variables: [
          Variable(phrase),
          Variable(like),
          Variable(like),
          Variable(limit),
        ],
        readsFrom: {verses},
      ).get();
      return _rowsToVerses(rows);
    }

    final rows = await customSelect(
      '''
      SELECT v.* FROM verses v
      WHERE v.text LIKE ?
         OR (v.pericope LIKE ?
             AND $pericopeOpening)
      ORDER BY v.book_id, v.chapter, v.verse
      LIMIT ?
      ''',
      variables: [Variable(like), Variable(like), Variable(limit)],
      readsFrom: {verses},
    ).get();
    return _rowsToVerses(rows);
  }

  Future<bool> _hasVersesFts() async {
    try {
      final rows = await customSelect(
        "SELECT 1 FROM sqlite_master "
        "WHERE type='table' AND name='verses_fts' LIMIT 1",
      ).get();
      if (rows.isEmpty) return false;
      final count = await customSelect(
        'SELECT COUNT(*) AS c FROM verses_fts',
      ).getSingle();
      return count.read<int>('c') > 0;
    } catch (_) {
      return false;
    }
  }

  List<VerseRow> _rowsToVerses(List<QueryRow> rows) => [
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

  Future<TranslationRow?> translation() =>
      select(translations).getSingleOrNull();
}
