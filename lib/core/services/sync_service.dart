import 'package:shared_preferences/shared_preferences.dart';

import '../db/user_db.dart';
import '../network/api_client.dart';
import 'download_service.dart';

enum SyncOutcome { upToDate, serverOlder, updated, failed }

/// Swap atomik: pointer versi dipindah hanya setelah kandidat divalidasi.
/// Rename file tidak tersedia di IndexedDB, jadi pointer = operasi atomik.
Future<bool> swapContentVersion(
  SharedPreferences prefs, {
  required int candidate,
  required Future<bool> Function(int version) validate,
}) async {
  const key = 'content_version';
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
  SyncService(this.api, this.download, this.userDb, this.prefs);

  final ApiClient api;
  final DownloadService download;
  final UserDb userDb;
  final SharedPreferences prefs;

  Future<SyncOutcome> checkAndApply({
    void Function(double progress)? onProgress,
  }) async {
    final local = prefs.getInt('content_version') ?? 1;
    try {
      final manifest = await api.manifest();
      if (manifest.version == local) return SyncOutcome.upToDate;
      if (manifest.version < local) return SyncOutcome.serverOlder;

      final ok = await download.downloadContent(manifest, onProgress: onProgress);
      await userDb.logSync(
        local,
        manifest.version,
        ok ? 'downloaded' : 'failed',
        ok ? 'paket siap, menunggu impor DB' : 'checksum/unduhan gagal',
      );
      return ok ? SyncOutcome.updated : SyncOutcome.failed;
    } catch (e) {
      await userDb.logSync(local, -1, 'failed', e.toString());
      return SyncOutcome.failed;
    }
  }
}
