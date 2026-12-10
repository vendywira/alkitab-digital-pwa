import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint;

part 'user_db.g.dart';

@DataClassName('HighlightRow')
class Highlights extends Table {
  IntColumn get verseId => integer()();

  /// Ayat terakhir rentang sorotan; null berarti satu ayat saja.
  IntColumn get refEndVerseId => integer().nullable()();
  TextColumn get color => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {verseId};
}

@DataClassName('NoteRow')
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get verseId => integer()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text()();

  /// Ayat terakhir rentang referensi; null berarti satu ayat saja.
  IntColumn get refEndVerseId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get importedFrom => text().nullable()();
}

@DataClassName('BookmarkRow')
class Bookmarks extends Table {
  IntColumn get verseId => integer()();

  /// Ayat terakhir rentang bookmark; null berarti satu ayat saja.
  IntColumn get refEndVerseId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {verseId};
}

@DataClassName('TagRow')
class Tags extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class NoteTags extends Table {
  IntColumn get noteId => integer()();
  IntColumn get tagId => integer()();

  @override
  Set<Column> get primaryKey => {noteId, tagId};
}

class VerseTags extends Table {
  IntColumn get verseId => integer()();
  IntColumn get tagId => integer()();

  @override
  Set<Column> get primaryKey => {verseId, tagId};
}

@DataClassName('AttachmentRow')
class Attachments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer()();
  TextColumn get kind => text()();
  TextColumn get storageKey => text()();
  IntColumn get bytesSize => integer().withDefault(const Constant(0))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();

  /// Posisi (offset teks) tempat lampiran ditampilkan; null = di akhir.
  IntColumn get position => integer().nullable()();
}

/// Blok referensi firman di dalam catatan; `position` = offset teks.
@DataClassName('NoteReferenceRow')
class NoteReferences extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer()();
  IntColumn get startVerseId => integer()();
  IntColumn get endVerseId => integer().nullable()();
  IntColumn get position => integer().nullable()();
}

@DataClassName('AudioSourceRow')
class AudioSources extends Table {
  TextColumn get translationId => text()();
  TextColumn get audioId => text()();
  TextColumn get name => text()();
  TextColumn get baseUrl => text()();
  TextColumn get karaokeVersion => text()();
  BoolColumn get hasTimings => boolean().withDefault(const Constant(true))();

  /// Perjanjian yang tersedia, mis. `PL,PB` atau `PB`.
  TextColumn get testaments => text().withDefault(const Constant('PL,PB'))();

  /// Nomor kitab yang punya audio, mis. `40`; kosong = semua kitab di
  /// [testaments].
  TextColumn get books => text().withDefault(const Constant(''))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {translationId};
}

@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get settingKey => text().named('key')();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {settingKey};
}

@DataClassName('SyncLogRow')
class SyncLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get at => dateTime().withDefault(currentDateAndTime)();
  IntColumn get fromVersion => integer()();
  IntColumn get toVersion => integer()();
  TextColumn get status => text()();
  TextColumn get message => text().nullable()();
}

/// `user_data.db` — satu-satunya DB yang ditulis saat runtime.
@DriftDatabase(
  tables: [
    Highlights,
    Notes,
    Bookmarks,
    Tags,
    NoteTags,
    VerseTags,
    Attachments,
    NoteReferences,
    AudioSources,
    Settings,
    SyncLogs,
  ],
)
class UserDb extends _$UserDb {
  UserDb(super.e);

  @override
  int get schemaVersion => 13;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      // `user_version` 0 padahal tabel sudah ada (migrasi terputus sebelum
      // versi tercatat): createAll akan gagal "table already exists". Pakai
      // jalur rekonsiliasi idempoten yang sama seperti upgrade.
      final rows = await customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'notes'",
      ).get();
      if (rows.isEmpty) {
        await m.createAll();
        await _createIndexes(m);
        await _createNotesFts(m);
        return;
      }
      await _upgrade(m);
    },
    onUpgrade: (m, from, to) => _upgrade(m, from: from),
  );

  Future<void> _upgrade(Migrator m, {int from = 0}) async {
    if (from < 2) {
      await _addColumn(m, notes, notes.title);
      await _addColumn(m, notes, notes.refEndVerseId);
    }
    if (from < 3) {
      await _addColumn(m, attachments, attachments.position);
    }
    if (from < 4) {
      await _addColumn(m, bookmarks, bookmarks.refEndVerseId);
    }
    if (from < 5 && await _createTable(m, noteReferences)) {
      // Backfill hanya saat tabel baru dibuat; mengulang akan menduplikasi.
      final old = await select(notes).get();
      for (final n in old.where((n) => n.verseId > 0)) {
        await into(noteReferences).insert(
          NoteReferencesCompanion.insert(
            noteId: n.id,
            startVerseId: n.verseId,
            endVerseId: Value(n.refEndVerseId),
            position: const Value(0),
          ),
        );
      }
    }
    if (from < 6) {
      await _createTable(m, audioSources);
    }
    if (from < 7) {
      await _addColumn(m, audioSources, audioSources.testaments);
    }
    if (from < 8) {
      await _createTable(m, verseTags);
    }
    if (from < 9) {
      await _addColumn(m, audioSources, audioSources.books);
    }
    if (from < 10) {
      final added = await _addColumn(m, highlights, highlights.refEndVerseId);
      // Sorotan lama tersimpan satu baris per ayat. Satukan ayat berurutan
      // dengan warna sama agar tampil sebagai satu rentang seperti bookmark.
      if (added) await _mergeHighlightRanges();
    }
    if (from < 11) {
      await _createIndexes(m);
    }
    if (from < 12) {
      // Indeks lama satu kolom diganti komposit supaya tie-break tidak perlu
      // TEMP B-TREE saat ORDER BY updated_at/created_at + id/verse_id.
      await m.database.customStatement(
        'DROP INDEX IF EXISTS idx_notes_updated_at',
      );
      await m.database.customStatement(
        'DROP INDEX IF EXISTS idx_bookmarks_created_at',
      );
      await _createIndexes(m);
    }
    if (from < 13) {
      await _createNotesFts(m);
    }
  }

  Future<void> _createNotesFts(Migrator m) async {
    await m.database.customStatement(
      'CREATE VIRTUAL TABLE IF NOT EXISTS notes_fts '
      'USING fts5(title, body, content=\'notes\', content_rowid=\'id\')',
    );
    await m.database.customStatement(
      "INSERT INTO notes_fts(notes_fts) VALUES ('rebuild')",
    );
    await m.database.customStatement(
      'CREATE TRIGGER IF NOT EXISTS notes_ai AFTER INSERT ON notes BEGIN '
      'INSERT INTO notes_fts(rowid, title, body) '
      'VALUES (new.id, new.title, new.body); END;',
    );
    await m.database.customStatement(
      'CREATE TRIGGER IF NOT EXISTS notes_ad AFTER DELETE ON notes BEGIN '
      'INSERT INTO notes_fts(notes_fts, rowid, title, body) '
      'VALUES (\'delete\', old.id, old.title, old.body); END;',
    );
    await m.database.customStatement(
      'CREATE TRIGGER IF NOT EXISTS notes_au AFTER UPDATE ON notes BEGIN '
      'INSERT INTO notes_fts(notes_fts, rowid, title, body) '
      'VALUES (\'delete\', old.id, old.title, old.body); '
      'INSERT INTO notes_fts(rowid, title, body) '
      'VALUES (new.id, new.title, new.body); END;',
    );
  }

  Future<void> _createIndexes(Migrator m) async {
    // Indeks untuk query yang dipakai saat baca catatan/sorotan/bookmark;
    // PK sudah mencakup pencarian by id, jadi hanya kolom filter/sortir.
    await m.database.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_notes_updated_at '
      'ON notes(updated_at DESC, id ASC)',
    );
    await m.database.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_attachments_note_id ON attachments(note_id)',
    );
    await m.database.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_note_references_note_id '
      'ON note_references(note_id)',
    );
    await m.database.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_bookmarks_created_at '
      'ON bookmarks(created_at DESC, verse_id ASC)',
    );
  }

  Future<void> _mergeHighlightRanges() async {
    final rows = await (select(
      highlights,
    )..orderBy([(h) => OrderingTerm.asc(h.verseId)])).get();
    var i = 0;
    while (i < rows.length) {
      final first = rows[i];
      var last = first.verseId;
      var j = i + 1;
      // Ayat dalam satu pasal berurutan id-nya (verseId + 1); perbedaan besar
      // menandai ganti pasal/kitab sehingga tidak digabung.
      while (j < rows.length &&
          rows[j].color == first.color &&
          rows[j].verseId == last + 1) {
        last = rows[j].verseId;
        j++;
      }
      if (last != first.verseId) {
        await (update(highlights)
              ..where((h) => h.verseId.equals(first.verseId)))
            .write(HighlightsCompanion(refEndVerseId: Value(last)));
        for (var k = i + 1; k < j; k++) {
          await (delete(
            highlights,
          )..where((h) => h.verseId.equals(rows[k].verseId))).go();
        }
      }
      i = j;
    }
  }

  /// Migrasi idempoten: DB yang sempat gagal di tengah upgrade (atau dibuka
  /// dua versi app sekaligus) bisa sudah punya kolom/tabel walau `user_version`
  /// masih lama. Tanpa cek ini, `ALTER TABLE` melempar "duplicate column name"
  /// dan app tidak pernah bisa boot lagi.
  Future<bool> _addColumn(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    final rows = await customSelect(
      'PRAGMA table_info(${table.actualTableName})',
    ).get();
    if (rows.any((r) => r.data['name'] == column.name)) return false;
    try {
      await m.addColumn(table, column);
      return true;
    } catch (e) {
      // PRAGMA bisa kosong di web (di dalam transaksi/shared worker), jadi
      // `ALTER` tetap dicoba; kalau kolomnya ternyata sudah ada, itu tujuan
      // akhirnya juga. Jangan gagalkan boot karena kondisi yang sudah benar.
      if (!'$e'.contains('duplicate column')) rethrow;
      debugPrint('migrasi: kolom ${column.name} sudah ada, dilewati.');
      return false;
    }
  }

  /// `true` kalau tabel benar-benar dibuat sekarang.
  Future<bool> _createTable(Migrator m, TableInfo table) async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(table.actualTableName)],
    ).get();
    if (rows.isNotEmpty) return false;
    try {
      await m.createTable(table);
    } catch (e) {
      if (!'$e'.contains('already exists')) rethrow;
      return false;
    }
    return true;
  }

  Future<void> setHighlight(int verseId, String color, {int? endVerseId}) =>
      into(highlights).insertOnConflictUpdate(
        HighlightsCompanion.insert(
          verseId: Value(verseId),
          color: color,
          refEndVerseId: Value(endVerseId),
        ),
      );

  Future<void> clearHighlight(int verseId) async {
    final row = await (select(
      highlights,
    )..where((h) => h.verseId.equals(verseId))).getSingleOrNull();
    await (delete(highlights)..where((h) => h.verseId.equals(verseId))).go();
    final end = row?.refEndVerseId ?? verseId;
    for (var v = verseId; v <= end; v++) {
      await _deleteOrphanVerseTags(v);
    }
  }

  /// Hapus baris sorotan tanpa membersihkan tag (dipakai saat ganti warna).
  Future<void> deleteHighlightRows(Iterable<HighlightRow> rows) =>
      transaction(() async {
        for (final h in rows) {
          await (delete(
            highlights,
          )..where((x) => x.verseId.equals(h.verseId))).go();
        }
      });

  /// Tag ayat ikut hilang saat tidak ada lagi bookmark/sorotan di ayat itu.
  Future<void> _deleteOrphanVerseTags(int verseId) async {
    final bookmark = await (select(
      bookmarks,
    )..where((b) => b.verseId.equals(verseId))).getSingleOrNull();
    final highlight = await (select(
      highlights,
    )..where((h) => h.verseId.equals(verseId))).getSingleOrNull();
    if (bookmark == null && highlight == null) {
      await (delete(verseTags)..where((v) => v.verseId.equals(verseId))).go();
    }
  }

  Future<List<HighlightRow>> allHighlights() => select(highlights).get();

  Future<bool> toggleBookmark(int verseId, {int? endVerseId}) async {
    final existing = await (select(
      bookmarks,
    )..where((b) => b.verseId.equals(verseId))).getSingleOrNull();
    if (existing != null) {
      await (delete(bookmarks)..where((b) => b.verseId.equals(verseId))).go();
      await _deleteOrphanVerseTags(verseId);
      return false;
    }
    await into(bookmarks).insertOnConflictUpdate(
      BookmarksCompanion.insert(
        verseId: Value(verseId),
        refEndVerseId: Value(endVerseId),
      ),
    );
    return true;
  }

  Future<List<BookmarkRow>> allBookmarks() => (select(
    bookmarks,
  )..orderBy([
        (b) => OrderingTerm.desc(b.createdAt),
        // Waktu bisa sama sampai milidetik; verseId menentukan urutan yang
        // stabil (tidak bergantung pada indeks).
        (b) => OrderingTerm.asc(b.verseId),
      ])).get();

  /// Hapus beberapa bookmark sekaligus; tag ayat yatim ikut dibersihkan.
  Future<void> deleteBookmarks(List<int> verseIds) => transaction(() async {
    for (final verseId in verseIds) {
      await (delete(bookmarks)..where((b) => b.verseId.equals(verseId))).go();
      await _deleteOrphanVerseTags(verseId);
    }
  });

  Future<void> restoreBookmarks(List<BookmarkRow> rows) async {
    for (final b in rows) {
      await into(bookmarks).insertOnConflictUpdate(b);
    }
  }

  Future<void> restoreHighlights(List<HighlightRow> rows) async {
    for (final h in rows) {
      await into(highlights).insertOnConflictUpdate(h);
    }
  }

  Future<int> saveNote({
    int? id,
    required int verseId,
    required String body,
    String title = '',
    int? refEndVerseId,
    List<int> tagIds = const [],
    String? importedFrom,
  }) async {
    return transaction(() async {
      final noteId = id == null
          ? await into(notes).insert(
              NotesCompanion.insert(
                verseId: verseId,
                body: body,
                title: Value(title),
                refEndVerseId: Value(refEndVerseId),
                updatedAt: Value(DateTime.now()),
                importedFrom: Value(importedFrom),
              ),
            )
          : (await (update(notes)..where((n) => n.id.equals(id))).write(
                  NotesCompanion(
                    verseId: Value(verseId),
                    body: Value(body),
                    title: Value(title),
                    refEndVerseId: Value(refEndVerseId),
                    updatedAt: Value(DateTime.now()),
                  ),
                )) ==
                0
          ? id
          : id;
      await (delete(noteTags)..where((n) => n.noteId.equals(noteId))).go();
      for (final tagId in tagIds) {
        await into(
          noteTags,
        ).insert(NoteTagsCompanion.insert(noteId: noteId, tagId: tagId));
      }
      return noteId;
    });
  }

  Future<List<NoteRow>> allNotes() => (select(notes)
        ..orderBy([
          (n) => OrderingTerm.desc(n.updatedAt),
          // Waktu bisa sama sampai milidetik; id menentukan urutan yang stabil
          // (tidak bergantung pada indeks) agar daftar tidak berubah-ubah.
          (n) => OrderingTerm.asc(n.id),
        ]))
      .get();

  /// Pencarian catatan lewat FTS5 (judul + isi). Mengembalikan id catatan yang
  /// cocok; fallback ke daftar kosong bila FTS tidak tersedia.
  Future<List<int>> searchNotes(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final phrase = '"${trimmed.replaceAll('"', '""')}"';
    try {
      final rows = await customSelect(
        'SELECT rowid FROM notes_fts WHERE notes_fts MATCH ?',
        variables: [Variable(phrase)],
      ).get();
      return [for (final r in rows) r.read<int>('rowid')];
    } catch (_) {
      return const [];
    }
  }

  Future<NoteRow?> note(int id) =>
      (select(notes)..where((n) => n.id.equals(id))).getSingleOrNull();

  Future<List<TagRow>> tagsOf(int noteId) async {
    final q = select(tags).join([
      innerJoin(noteTags, noteTags.tagId.equalsExp(tags.id)),
    ])..where(noteTags.noteId.equals(noteId));
    return (await q.get()).map((r) => r.readTable(tags)).toList();
  }

  Future<Map<int, List<TagRow>>> tagsByNote() async {
    final rows = await select(noteTags).get();
    final all = await allTags();
    final byId = {for (final t in all) t.id: t};
    final out = <int, List<TagRow>>{};
    for (final r in rows) {
      final t = byId[r.tagId];
      if (t != null) out.putIfAbsent(r.noteId, () => []).add(t);
    }
    return out;
  }

  Future<Map<int, List<TagRow>>> tagsByVerse() async {
    final rows = await select(verseTags).get();
    final all = await allTags();
    final byId = {for (final t in all) t.id: t};
    final out = <int, List<TagRow>>{};
    for (final r in rows) {
      final t = byId[r.tagId];
      if (t != null) out.putIfAbsent(r.verseId, () => []).add(t);
    }
    return out;
  }

  Future<void> deleteNotes(List<int> ids) => transaction(() async {
    await (delete(noteTags)..where((n) => n.noteId.isIn(ids))).go();
    await (delete(attachments)..where((a) => a.noteId.isIn(ids))).go();
    await (delete(noteReferences)..where((r) => r.noteId.isIn(ids))).go();
    await (delete(notes)..where((n) => n.id.isIn(ids))).go();
  });

  Future<void> restoreNotes(List<NoteRow> rows) => transaction(() async {
    for (final n in rows) {
      await into(notes).insertOnConflictUpdate(n);
    }
  });

  Future<void> restoreTags(List<NoteTagsCompanion> links) async {
    for (final l in links) {
      await into(noteTags).insertOnConflictUpdate(l);
    }
  }

  Future<List<NoteTagsCompanion>> linksOf(List<int> noteIds) async {
    final rows = await (select(
      noteTags,
    )..where((n) => n.noteId.isIn(noteIds))).get();
    return rows
        .map((r) => NoteTagsCompanion.insert(noteId: r.noteId, tagId: r.tagId))
        .toList();
  }

  Future<List<TagRow>> allTags() =>
      (select(tags)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();

  Future<int> createTag(String name) async {
    final existing = await (select(
      tags,
    )..where((t) => t.name.equals(name))).getSingleOrNull();
    if (existing != null) return existing.id;
    return into(tags).insert(TagsCompanion.insert(name: name));
  }

  Future<void> setTagLinks(int noteId, List<int> tagIds) =>
      transaction(() async {
        await (delete(noteTags)..where((n) => n.noteId.equals(noteId))).go();
        for (final tagId in tagIds) {
          await into(
            noteTags,
          ).insert(NoteTagsCompanion.insert(noteId: noteId, tagId: tagId));
        }
      });

  Future<void> setVerseTagLinks(int verseId, List<int> tagIds) =>
      transaction(() async {
        await (delete(verseTags)..where((v) => v.verseId.equals(verseId))).go();
        for (final tagId in tagIds) {
          await into(
            verseTags,
          ).insert(VerseTagsCompanion.insert(verseId: verseId, tagId: tagId));
        }
      });

  Future<void> saveAttachments(int noteId, List<AttachmentsCompanion> items) =>
      transaction(() async {
        await (delete(attachments)..where((a) => a.noteId.equals(noteId))).go();
        for (final a in items) {
          await into(attachments).insert(a);
        }
      });

  Future<void> restoreAttachments(List<AttachmentRow> rows) async {
    for (final r in rows) {
      await into(attachments).insertOnConflictUpdate(
        AttachmentsCompanion.insert(
          id: Value(r.id),
          noteId: r.noteId,
          kind: r.kind,
          storageKey: r.storageKey,
          bytesSize: Value(r.bytesSize),
          durationMs: Value(r.durationMs),
          position: Value(r.position),
        ),
      );
    }
  }

  Future<List<AttachmentRow>> allAttachments() => select(attachments).get();

  Future<List<AttachmentRow>> attachmentsOf(int noteId) =>
      (select(attachments)..where((a) => a.noteId.equals(noteId))).get();

  Future<void> saveReferences(
    int noteId,
    List<NoteReferencesCompanion> items,
  ) => transaction(() async {
    await (delete(noteReferences)..where((r) => r.noteId.equals(noteId))).go();
    for (final r in items) {
      await into(noteReferences).insert(r);
    }
  });

  Future<List<NoteReferenceRow>> referencesOf(int noteId) =>
      (select(noteReferences)
            ..where((r) => r.noteId.equals(noteId))
            ..orderBy([(r) => OrderingTerm.asc(r.position)]))
          .get();

  Future<List<NoteReferenceRow>> allNoteReferences() =>
      select(noteReferences).get();

  Future<void> restoreReferences(List<NoteReferenceRow> rows) async {
    for (final r in rows) {
      await into(noteReferences).insertOnConflictUpdate(r);
    }
  }

  Future<void> saveAudioSource(AudioSourcesCompanion row) =>
      into(audioSources).insertOnConflictUpdate(row);

  Future<AudioSourceRow?> audioSourceFor(String translationId) => (select(
    audioSources,
  )..where((a) => a.translationId.equals(translationId))).getSingleOrNull();

  Future<String?> setting(String key) async {
    final row = await (select(
      settings,
    )..where((s) => s.settingKey.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) =>
      into(settings).insertOnConflictUpdate(
        SettingsCompanion.insert(settingKey: key, value: value),
      );

  Future<void> logSync(int from, int to, String status, [String? message]) =>
      into(syncLogs).insert(
        SyncLogsCompanion.insert(
          fromVersion: from,
          toVersion: to,
          status: status,
          message: Value(message),
        ),
      );
}
