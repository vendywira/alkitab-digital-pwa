import 'dart:io';

import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/features/reader/bible_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final source = File(
    p.join('..', 'alkitab-api', 'data', 'output', 'alkitab_content.db'),
  );

  test('store memuat pasal dari DB backend', () async {
    final dir = await Directory.systemTemp.createTemp('reader_store');
    final copy = await source.copy(p.join(dir.path, 'content.db'));
    final db = ContentDb(NativeDatabase(copy));
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    final bible = BibleStore(db);
    await bible.load();
    expect(bible.books.length, 66);
    expect(bible.verses, isNotEmpty);

    await bible.open(43, 3);
    expect(bible.verses.length, 36);
    expect(bible.verses.first.verseText, contains('Nikodemus'));
  }, skip: !source.existsSync());
}
