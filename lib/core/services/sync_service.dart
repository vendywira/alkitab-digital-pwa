import 'package:shared_preferences/shared_preferences.dart';

import '../db/user_db.dart';
import '../network/api_client.dart';
import 'content_package.dart';
import 'download_service.dart';
import 'storage_service.dart';

/// `downloaded` = paket terverifikasi tersimpan, aktif saat aplikasi dibuka ulang.
enum SyncOutcome { upToDate, serverOlder, downloaded, failed }

/// Swap atomik: pointer versi dipindah hanya setelah kandidat divalidasi.
/// Rename file tidak tersedia di IndexedDB, jadi pointer = operasi atomik.
Future<bool> swapContentVersion(
  SharedPreferences prefs, {
  required int candidate,
  required Future<bool> Function(int version) validate,
}) async {
  const key = contentVersionKey;
  final current = prefs.getInt(key) ?? 0;
  if (candidate <= current) return false;
  final ok = await validate(candidate);
  if (!ok) return false;
  try {
    await prefs.setInt(key, candidate);
  } catch (_) {
    await prefs.setInt(key, current);
    return false;
  }
  return true;
}

class SyncService {
  SyncService(this.api, this.download, this.userDb, this.prefs, this.storage);

  final ApiClient api;
  final DownloadService download;
  final UserDb userDb;
  final SharedPreferences prefs;
  final StorageService storage;

  Future<SyncOutcome> checkAndApply({
    void Function(double progress)? onProgress,
  }) async {
    final local = await activeContentVersion(prefs);
    try {
      final manifest = await api.manifest();
      if (manifest.version == local) return SyncOutcome.upToDate;
      if (manifest.version < local) return SyncOutcome.serverOlder;

      final ok = await download.downloadContent(manifest, onProgress: onProgress);

      // `downloadContent` sudah menyimpan byte saat checksum cocok; pointer baru
      // naik setelah kandidat terbukti ada. Paket hilang tanpa versi baru
      // ditangani saat boot berikutnya (`bootstrap` mengunduh ulang).
      final swapped = ok &&
          await swapContentVersion(
            prefs,
            candidate: manifest.version,
            validate: (v) async => await storage.readFile(packageKey(v)) != null,
          );

      await userDb.logSync(
        local,
        manifest.version,
        swapped ? 'downloaded' : 'failed',
        swapped ? 'paket tersimpan + checksum cocok' : 'checksum/unduhan gagal',
      );
      return swapped ? SyncOutcome.downloaded : SyncOutcome.failed;
    } catch (e) {
      await userDb.logSync(local, -1, 'failed', e.toString());
      return SyncOutcome.failed;
    }
  }
}
