import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/seed.dart';
import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/features/reader/highlight_store.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ContentDb content;
  late UserDb user;
  late HighlightStore store;

  setUp(() async {
    content = ContentDb(DatabaseConnection(NativeDatabase.memory()));
    user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    await SeedService.seedContent(content);
    store = HighlightStore(user, content);
  });

  tearDown(() async {
    await content.close();
    await user.close();
  });

  test('seedDemo mengisi catatan, tag, bookmark, sorotan', () async {
    await store.seedDemo();
    expect(store.notes.length, 4);
    expect(store.tags.length, greaterThanOrEqualTo(3));
    expect(store.bookmarks.length, 3);
    expect(store.highlights.length, 3);
    expect(store.tagsByNote[store.notes.first.id], isNotEmpty);
  });

  test('hapus lalu undo mengembalikan catatan dan tag', () async {
    await store.seedDemo();
    final ids = store.notes.take(2).map((n) => n.id).toList();
    final tagCountBefore = store.tagsByNote.length;

    for (final id in ids) {
      store.toggleSelect(id);
    }
    expect(store.hasSelection, isTrue);

    await store.deleteSelected();
    expect(store.notes.length, 2);
    expect(store.selectedNoteIds, isEmpty);

    await store.undoDelete();
    expect(store.notes.length, 4);
    expect(store.tagsByNote.length, tagCountBefore);
  });

  test('undo mengembalikan lampiran catatan', () async {
    await store.seedDemo();
    final note = store.notes.firstWhere((n) => n.verseId == 1001003);
    final before = await user.attachmentsOf(note.id);
    expect(before, isNotEmpty);

    store.toggleSelect(note.id);
    await store.deleteSelected();
    expect(await user.attachmentsOf(note.id), isEmpty);

    await store.undoDelete();
    expect((await user.attachmentsOf(note.id)).length, before.length);
  });

  test('highlight bisa dipasang dan dihapus', () async {
    await store.setHighlight(1001003, 'yellow');
    expect(store.highlights.single.verseId, 1001003);
    await store.setHighlight(1001003, null);
    expect(store.highlights, isEmpty);
  });

  test('highlight rentang disimpan sebagai satu baris', () async {
    await store.setHighlights([1001001, 1001002, 1001003], 'green');

    final row = store.highlights.single;
    expect(row.verseId, 1001001);
    expect(row.refEndVerseId, 1001003);
    expect(store.highlightAt(1001002)?.verseId, 1001001);
    expect(store.highlightAt(1001004), null);

    // Mengetuk ayat mana pun dalam rentang menghapus seluruh rentang.
    await store.setHighlight(1001002, null);
    expect(store.highlights, isEmpty);
  });

  test('ganti warna rentang mempertahankan tag ayat', () async {
    await store.setHighlights([1001001, 1001002], 'yellow');
    final tagId = await store.createTag('iman');
    await store.setVerseTags(1001001, [tagId]);

    await store.setHighlights([1001001, 1001002], 'green');

    expect(store.highlights.single.color, 'green');
    expect(store.tagsByVerse[1001001]?.map((t) => t.name), ['iman']);
  });

  test('bookmark toggle', () async {
    await store.toggleBookmark(1001003);
    expect(store.bookmarks.length, 1);
    await store.toggleBookmark(1001003);
    expect(store.bookmarks, isEmpty);
  });

  test('bookmark rentang menyimpan ayat akhir', () async {
    await store.toggleBookmark(1001003, endVerseId: 1001005);
    final b = store.bookmarks.single;
    expect(b.verseId, 1001003);
    expect(b.refEndVerseId, 1001005);
    expect(store.bookmarkAt(1001004)?.verseId, 1001003);
    expect(store.bookmarkAt(1001006), null);
    await store.toggleBookmark(1001003);
    expect(store.bookmarks, isEmpty);
  });

  test('tag ayat tersimpan dan terbaca', () async {
    final id = await store.createTag('iman');
    await store.setVerseTags(1001003, [id]);

    expect(store.tagsByVerse[1001003]!.map((t) => t.name), ['iman']);
    expect(store.usedTags.map((t) => t.name), contains('iman'));
  });

  test('tag ayat hilang saat bookmark dan sorotan dihapus', () async {
    final id = await store.createTag('iman');
    await user.toggleBookmark(1001003);
    await user.setHighlight(1001003, 'yellow');
    await store.setVerseTags(1001003, [id]);

    await user.toggleBookmark(1001003);
    await store.load();
    expect(store.tagsByVerse[1001003], isNotEmpty);

    await user.clearHighlight(1001003);
    await store.load();
    expect(store.tagsByVerse.containsKey(1001003), isFalse);
  });

  test(
    'seleksi bookmark: tandai semua, hapus, dan undo memulihkan tag',
    () async {
      await store.toggleBookmark(1001003);
      final tagId = await store.createTag('iman');
      await store.setVerseTags(1001003, [tagId]);

      store.selectAllBookmarks([1001003]);
      expect(store.selectedBookmarkIds, {1001003});
      expect(store.hasSelection, isTrue);

      await store.deleteSelectedBookmarks();
      expect(store.bookmarks, isEmpty);
      expect(store.selectedBookmarkIds, isEmpty);
      expect(store.hasSelection, isFalse);
      expect(store.tagsByVerse.containsKey(1001003), isFalse);

      await store.undoDeleteBookmarks();
      expect(store.bookmarks.single.verseId, 1001003);
      expect(store.tagsByVerse[1001003]?.map((t) => t.name), ['iman']);
    },
  );

  test(
    'seleksi sorotan: tandai semua, hapus, dan undo memulihkan tag',
    () async {
      await store.setHighlight(1001003, 'yellow');
      final tagId = await store.createTag('doa');
      await store.setVerseTags(1001003, [tagId]);

      store.selectAllHighlights([1001003]);
      expect(store.selectedHighlightIds, {1001003});

      await store.deleteSelectedHighlights();
      expect(store.highlights, isEmpty);
      expect(store.selectedHighlightIds, isEmpty);
      expect(store.tagsByVerse.containsKey(1001003), isFalse);

      await store.undoDeleteHighlights();
      expect(store.highlights.single.verseId, 1001003);
      expect(store.highlights.single.color, 'yellow');
      expect(store.tagsByVerse[1001003]?.map((t) => t.name), ['doa']);
    },
  );

  test('pilihan dibersihkan saat entrinya sudah tidak ada', () async {
    await store.toggleBookmark(1001003);
    await store.setHighlight(1001005, 'blue');
    store.selectAllBookmarks([1001003]);
    store.selectAllHighlights([1001005]);

    await user.toggleBookmark(1001003);
    await user.clearHighlight(1001005);
    await store.load();

    expect(store.selectedBookmarkIds, isEmpty);
    expect(store.selectedHighlightIds, isEmpty);
    expect(store.hasSelection, isFalse);
  });

  test('label ayat dari verse id', () {
    expect(
      verseLabelFor({1: 'Kejadian', 43: 'Yohanes'}, 1001003),
      'Kejadian 1:3',
    );
    expect(
      verseLabelFor({1: 'Kejadian', 43: 'Yohanes'}, 43003016),
      'Yohanes 3:16',
    );
  });
}
