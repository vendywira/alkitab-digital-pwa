import 'dart:typed_data';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift_flutter/drift_flutter.dart';

import 'content_db.dart';
import 'package_file.dart';
import 'user_db.dart';

/// Membuka dua DB terpisah. Konten hanya ditulis saat instalasi paket.
class DbManager {
  DbManager._(this.content, this.user, this.contentVersion);

  final ContentDb content;
  final UserDb user;
  final int contentVersion;

  /// Prefix `_pkg` menjaga DB seed lama (`alkitab_content_v1`) di mesin dev
  /// tidak terpakai lagi. Terjemahan selain `tb` mendapat nama sendiri supaya
  /// dua terjemahan dengan nomor versi sama tidak bertukar isi.
  static String contentDbName(int version, {String translation = 'tb'}) =>
      translation == 'tb'
      ? 'alkitab_content_pkg$version'
      : 'alkitab_content_pkg_${translation}_$version';

  /// DB konten saja — dipakai untuk memvalidasi paket kandidat tanpa menyentuh
  /// DB pengguna yang sedang terbuka.
  static Future<ContentDb> openContent({
    required int version,
    Uint8List? package,
    String translation = 'tb',
  }) async {
    final name = contentDbName(version, translation: translation);
    if (package != null) await writePackageIfAbsent(name, package);
    return ContentDb(_open(name, package: package));
  }

  static Future<DbManager> open({
    required int version,
    Uint8List? package,
    String translation = 'tb',
  }) async {
    final content = await openContent(
      version: version,
      package: package,
      translation: translation,
    );
    final user = UserDb(_open('user_data', package: null));

    return DbManager._(content, user, version);
  }

  /// Native: `package` sudah ditulis ke `<documents>/<name>.sqlite` sebelum
  /// dipanggil. Web: byte yang sama dipakai drift sebagai isi DB pertama.
  static QueryExecutor _open(String name, {Uint8List? package}) =>
      driftDatabase(
        name: name,
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
          initializeDatabase: package == null ? null : () async => package,
        ),
      );

  Future<void> close() async {
    await content.close();
    await user.close();
  }
}
