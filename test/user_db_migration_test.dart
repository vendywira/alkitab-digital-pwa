import 'dart:io';

import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  test('upgrade dari user_version lama tidak melempar duplicate column', () async {
    final dir = await Directory.systemTemp.createTemp('userdb');
    final file = File('${dir.path}/user.sqlite');

    var db = UserDb(NativeDatabase(file));
    await db.into(db.notes).insert(
      NotesCompanion.insert(verseId: 1001, body: 'catatan'),
    );
    // Simulasi DB yang kolomnya sudah ditambah tapi user_version tertinggal.
    await db.customStatement('PRAGMA user_version = 3');
    await db.close();

    db = UserDb(NativeDatabase(file));
    expect(await db.select(db.notes).get(), hasLength(1));
    expect((await db.select(db.notes).get()).single.body, 'catatan');
    await db.close();

    await dir.delete(recursive: true);
  });

  test('user_version 0 dengan tabel yang sudah ada tidak gagal create', () async {
    final dir = await Directory.systemTemp.createTemp('userdb');
    final file = File('${dir.path}/user.sqlite');

    var db = UserDb(NativeDatabase(file));
    await db.close();
    // Tabel v9 sudah ada, tapi versi direset seperti migrasi yang terputus.
    final raw = sqlite3.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 0');
    raw.dispose();

    db = UserDb(NativeDatabase(file));
    expect(await db.select(db.notes).get(), isEmpty);
    await db.close();

    await dir.delete(recursive: true);
  });
}
