import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift_flutter/drift_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/reader/highlight_store.dart';
import 'content_db.dart';
import 'seed.dart';
import 'user_db.dart';

/// Membuka dua DB terpisah. Konten hanya ditulis saat instalasi (seed).
class DbManager {
  DbManager._(this.content, this.user, this.contentVersion);

  final ContentDb content;
  final UserDb user;
  final int contentVersion;

  static const contentVersionKey = 'content_version';
  static const downloadedKey = 'isContentDownloaded';

  static Future<DbManager> open(SharedPreferences prefs) async {
    var version = prefs.getInt(contentVersionKey) ?? 0;
    if (version <= 0) {
      version = 1;
      await prefs.setInt(contentVersionKey, version);
    }

    final content = ContentDb(_open('alkitab_content_v$version'));
    final user = UserDb(_open('user_data'));

    if (!(prefs.getBool(downloadedKey) ?? false)) {
      await SeedService.seedContent(content);
      await prefs.setBool(downloadedKey, true);
    }

    final manager = DbManager._(content, user, version);
    final store = HighlightStore(user, content);
    await store.seedDemo();
    return manager;
  }

  /// Web wajib diberi lokasi `sqlite3.wasm` + `drift_worker.js`; native abaikan.
  static QueryExecutor _open(String name) => driftDatabase(
        name: name,
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      );

  Future<void> close() async {
    await content.close();
    await user.close();
  }
}
