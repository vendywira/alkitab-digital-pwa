import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../app/scope.dart';
import '../features/audio_player/audio_store.dart';
import '../features/download_manager/download_store.dart';
import '../features/reader/bible_store.dart';
import '../features/reader/highlight_store.dart';
import '../features/settings/settings_store.dart';
import '../features/sync/sync_store.dart';
import '../features/video_player/video_store.dart';
import 'db/db_manager.dart';
import 'network/api_client.dart';
import 'services/audio_service.dart';
import 'services/content_package.dart';
import 'services/download_service.dart';
import 'services/storage_service.dart';
import 'services/sync_service.dart';
import 'services/video_service.dart';

class ContentInstallException implements Exception {
  const ContentInstallException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Syarat paket dianggap utuh: TB penuh 66 kitab, 31.102 ayat.
const int _minBooks = 66;
const int _minVerses = 30000;

/// Ambil paket (unduh kalau belum ada), buka DB kontennya, lalu bangun store.
/// Melempar [ContentInstallException] kalau paket tidak bisa dipakai.
Future<AppDeps> bootstrap(
  SharedPreferences prefs,
  StorageService storage, {
  void Function(double progress, String message)? onProgress,
}) async {
  final api = ApiClient();
  final downloader = DownloadService(api, storage);

  var version = await activeContentVersion(prefs);
  var package = await activePackage(prefs, storage);

  if (package == null) {
    onProgress?.call(0, 'Mengambil informasi paket…');
    final manifest = await api.manifest();
    final ok = await downloader.downloadContent(
      manifest,
      onProgress: (p) => onProgress?.call(p, 'Mengunduh Alkitab TB…'),
    );
    if (!ok) throw const ContentInstallException('Unduhan gagal.');

    final bytes = await storage.readFile(packageKey(manifest.version));
    if (bytes == null) throw const ContentInstallException('Paket tidak tersimpan.');
    await savePackage(prefs, storage, manifest.version, bytes);

    version = await activeContentVersion(prefs);
    package = bytes;
  }

  onProgress?.call(1, 'Membuka Alkitab…');
  final manager = await DbManager.open(prefs, version: version, package: package);

  final books = (await manager.content.allBooks()).length;
  final verses = await manager.content.verseCount();
  if (books < _minBooks || verses < _minVerses) {
    await manager.close();
    await clearActivePackage(prefs, storage);
    throw ContentInstallException(
      'Paket tidak lengkap ($books kitab, $verses ayat).',
    );
  }

  final settings = SettingsStore(prefs)..load();
  final bible = BibleStore(manager.content);
  await bible.load();

  final highlights = HighlightStore(manager.user, manager.content);
  await highlights.load();

  final audioService = AudioService(storage);
  final deps = AppDeps(
    bible: bible,
    highlights: highlights,
    settings: settings,
    downloads: DownloadStore(api, downloader),
    sync: SyncStore(SyncService(api, downloader, manager.user, prefs, storage)),
    audio: AudioStore(audioService),
    video: VideoStore(VideoService()),
    storage: storage,
    audioService: audioService,
  );
  deps.audio.init();

  // Versi lebih baru dipakai pada peluncuran berikutnya; kegagalan di sini
  // tidak boleh menghalangi pemakaian paket yang sudah aktif.
  unawaited(_refreshQuietly(prefs, storage, api));

  return deps;
}

Future<void> _refreshQuietly(
  SharedPreferences prefs,
  StorageService storage,
  ApiClient api,
) async {
  try {
    final manifest = await api.manifest();
    if (manifest.version <= await activeContentVersion(prefs)) return;
    final ok = await DownloadService(api, storage).downloadContent(manifest);
    if (!ok) return;
    final bytes = await storage.readFile(packageKey(manifest.version));
    if (bytes != null) await savePackage(prefs, storage, manifest.version, bytes);
  } catch (_) {
    // Offline atau server mati: paket aktif tetap dipakai.
  }
}
