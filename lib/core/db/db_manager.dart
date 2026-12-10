import 'dart:typed_data';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift_flutter/drift_flutter.dart';

import 'content_db.dart';
import 'package_file.dart';
import 'package_loader.dart';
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
  ///
  /// [packageLoader] hanya dipanggil kalau database belum ada. Salinan byte
  /// tidak disimpan di closure, jadi tidak menahan memori sepanjang sesi.
  static Future<ContentDb> openContent({
    required int version,
    Uint8List? package,
    PackageLoader? packageLoader,
    String translation = 'tb',
  }) async {
    final name = contentDbName(version, translation: translation);
    final load = package != null ? () async => package : packageLoader;
    if (load != null) await writePackageIfAbsent(name, load);
    return ContentDb(_open(name, initialize: load));
  }

  static Future<DbManager> open({
    required int version,
    Uint8List? package,
    PackageLoader? packageLoader,
    String translation = 'tb',
  }) async {
    final content = await openContent(
      version: version,
      package: package,
      packageLoader: packageLoader,
      translation: translation,
    );
    final user = UserDb(_open('user_data'));

    return DbManager._(content, user, version);
  }

  /// Native: paket ditulis ke `<documents>/<name>.sqlite` sebelum dibuka.
  /// Web: byte yang sama dipakai drift sebagai isi DB pertama.
  static QueryExecutor _open(String name, {PackageLoader? initialize}) =>
      driftDatabase(
        name: name,
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
          initializeDatabase: initialize == null ? null : () => initialize(),
        ),
      );

  Future<void> close() async {
    await content.close();
    await user.close();
  }
}
