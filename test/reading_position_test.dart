import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/seed.dart';
import 'package:alkitab_pwa/features/reader/bible_store.dart';
import 'package:alkitab_pwa/features/settings/settings_store.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ContentDb> seededDb() async {
    final db = ContentDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(db.close);
    await SeedService.seedContent(db);
    return db;
  }

  test('posisi baca tersimpan dan dipulihkan', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final settings = SettingsStore(prefs)..load();
    await settings.saveReadingPosition(43, 3, 16);

    // Instans baru = proses aplikasi berikutnya.
    final reloaded = SettingsStore(prefs)..load();
    expect(reloaded.lastReadBookId, 43);
    expect(reloaded.lastReadChapter, 3);
    expect(reloaded.lastReadVerse, 16);

    final bible = BibleStore(await seededDb());
    await bible.load();
    await bible.reopenAt(
      reloaded.lastReadBookId,
      reloaded.lastReadChapter,
      reloaded.lastReadVerse,
    );
    expect(bible.bookId, 43);
    expect(bible.chapter, 3);
    expect(bible.focusVerse, 16);
    expect(bible.focusBookId, 43);
    expect(bible.focusChapter, 3);
  });

  test('posisi tersimpan dengan kitab tidak dikenal diabaikan', () async {
    final bible = BibleStore(await seededDb());
    await bible.load();
    await bible.reopenAt(99, 5, 3);
    expect(bible.bookId, 1);
    expect(bible.chapter, 1);
    expect(bible.focusVerse, 0);
  });
}
