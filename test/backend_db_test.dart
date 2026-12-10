import 'dart:io';

import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Integrasi nyata: DB yang dihasilkan `alkitab-api/build_content.py` harus bisa
/// dibuka drift apa adanya (nama tabel, kolom `text`, `id` ayat).
/// Dilewati kalau artefak backend belum di-build.
void main() {
  final source = File(
    p.join('..', 'alkitab-api', 'data', 'output', 'alkitab_content.db'),
  );

  test(
    'DB hasil backend terbaca drift',
    () async {
      final dir = await Directory.systemTemp.createTemp('alkitab_backend_db');
      final copy = await source.copy(p.join(dir.path, 'alkitab.db'));
      final db = ContentDb(NativeDatabase(copy));
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });

      expect((await db.allBooks()).length, 66);
      expect(await db.verseCount(), 31102);

      final kejadian = await db.chapterVerses(1, 1);
      expect(
        kejadian.first.verseText,
        'Pada mulanya Allah menciptakan langit dan bumi.',
      );
      expect(
        (await db.verseById(43003016))!.verseText,
        contains('kasih Allah'),
      );
      expect((await db.chapterVerses(19, 119)).length, 176);

      // drift memakai `user_version` sebagai schemaVersion; backend menulisnya 3.
      final pragma = await db.customSelect('PRAGMA user_version').getSingle();
      expect(pragma.data.values.first, 3);
    },
    skip: source.existsSync() ? false : 'artefak alkitab-api belum di-build',
  );
}
