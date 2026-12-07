import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/services/backup_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late UserDb db;

  setUp(() => db = UserDb(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> clearAll() async {
    await db.delete(db.noteReferences).go();
    await db.delete(db.noteTags).go();
    await db.delete(db.verseTags).go();
    await db.delete(db.notes).go();
    await db.delete(db.highlights).go();
    await db.delete(db.bookmarks).go();
    await db.delete(db.tags).go();
  }

  test('cadangkan lalu pulihkan mempertahankan semua data', () async {
    final tagId = await db
        .into(db.tags)
        .insert(TagsCompanion.insert(name: 'iman'));
    final noteId = await db
        .into(db.notes)
        .insert(NotesCompanion.insert(verseId: 1001, body: 'renungan'));
    await db.into(db.highlights).insert(
      HighlightsCompanion.insert(verseId: const Value(1001), color: 'kuning'),
    );
    await db
        .into(db.bookmarks)
        .insert(BookmarksCompanion.insert(verseId: const Value(2002)));
    await db.into(db.noteTags).insert(
      NoteTagsCompanion.insert(noteId: noteId, tagId: tagId),
    );
    await db.into(db.verseTags).insert(
      VerseTagsCompanion.insert(verseId: 1001, tagId: tagId),
    );
    await db.into(db.noteReferences).insert(
      NoteReferencesCompanion.insert(noteId: noteId, startVerseId: 1002),
    );

    final json = await BackupService(db).exportJson();
    await clearAll();
    final counts = await BackupService(db).importJson(json);

    expect(counts['notes'], 1);
    expect(counts['highlights'], 1);
    expect(counts['bookmarks'], 1);
    expect((await db.select(db.notes).get()).single.body, 'renungan');
    expect((await db.select(db.highlights).get()).single.color, 'kuning');
    expect((await db.select(db.bookmarks).get()).single.verseId, 2002);
    expect((await db.select(db.noteTags).get()).length, 1);
    expect((await db.select(db.verseTags).get()).length, 1);
    expect((await db.select(db.noteReferences).get()).length, 1);
    expect((await db.select(db.tags).get()).single.name, 'iman');
  });

  test('tag dicocokkan lewat nama saat ID berbeda', () async {
    final oldTag = await db
        .into(db.tags)
        .insert(TagsCompanion.insert(name: 'kasih'));
    final noteId = await db
        .into(db.notes)
        .insert(NotesCompanion.insert(verseId: 3003, body: 'x'));
    await db.into(db.noteTags).insert(
      NoteTagsCompanion.insert(noteId: noteId, tagId: oldTag),
    );
    final json = await BackupService(db).exportJson();

    await clearAll();
    // Tag dengan nama sama sudah ada dengan ID lain.
    final newTag = await db
        .into(db.tags)
        .insert(TagsCompanion.insert(name: 'kasih'));
    await BackupService(db).importJson(json);

    expect((await db.select(db.tags).get()).length, 1);
    expect((await db.select(db.noteTags).get()).single.tagId, newTag);
  });

  test('berkas bukan cadangan ditolak', () async {
    expect(
      () => BackupService(db).importJson('{"format":"lain"}'),
      throwsFormatException,
    );
  });
}
