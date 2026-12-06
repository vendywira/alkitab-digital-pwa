import 'package:shared_preferences/shared_preferences.dart';

import '../db/content_db.dart';
import '../db/db_manager.dart';
import '../network/api_client.dart';
import '../../features/reader/bible_store.dart';
import '../../features/reader/highlight_store.dart';
import '../../features/settings/settings_store.dart';
import 'content_package.dart';
import 'storage_service.dart';

/// Ganti terjemahan aktif tanpa reload aplikasi: paket yang sudah diunduh
/// dibuka sebagai DB konten baru, lalu store memuat ulang isinya.
class ContentSwitcher {
  ContentSwitcher({
    required this.storage,
    required this.prefs,
    required this.bible,
    required this.highlights,
    required this.settings,
  });

  final StorageService storage;
  final SharedPreferences prefs;
  final BibleStore bible;
  final HighlightStore highlights;
  final SettingsStore settings;

  Future<bool> switchTo(Manifest m) async {
    final bytes = await storage.readFile(
      packageKey(m.version, translation: m.translationId),
    );
    if (bytes == null) return false;

    ContentDb? next;
    try {
      next = await DbManager.openContent(
        version: m.version,
        package: bytes,
        translation: m.translationId,
      );
      final books = (await next.allBooks()).length;
      final verses = await next.verseCount();
      if (books < minContentBooks || verses < minContentVerses) {
        await next.close();
        return false;
      }
    } catch (_) {
      try {
        await next?.close();
      } catch (_) {}
      return false;
    }

    final old = bible.db;
    await markInstalled(prefs, m.translationId, m.version);
    await setActiveTranslation(prefs, m.translationId, m.version);
    await prefs.setString('translation', m.abbreviation);
    await settings.setTranslation(m.abbreviation);

    await bible.swapContent(next);
    await highlights.swapContent(next);
    if (!identical(old, next)) {
      try {
        await old.close();
      } catch (_) {
        // DB lama tidak dipakai lagi; gagal menutup tidak fatal.
      }
    }
    return true;
  }
}
