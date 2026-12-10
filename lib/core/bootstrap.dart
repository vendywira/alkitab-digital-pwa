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
import 'db/content_db.dart';
import 'db/db_manager.dart';
import 'db/package_file.dart';
import 'network/api_client.dart';
import 'services/audio_chapter_service.dart';
import 'services/audio_service.dart';
import 'services/content_switcher.dart';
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

/// Ambil paket (unduh kalau belum ada), buka DB kontennya, lalu bangun store.
/// Melempar [ContentInstallException] kalau paket tidak bisa dipakai.
///
/// [api] dan [refresh] hanya untuk test.
Future<AppDeps> bootstrap(
  SharedPreferences prefs,
  StorageService storage, {
  ApiClient? api,
  bool refresh = true,
  void Function(double progress, String message)? onProgress,
}) async {
  final client = api ?? ApiClient();
  final downloader = DownloadService(client, storage);

  var version = await activeContentVersion(prefs);
  final translation = activeTranslationId(prefs);
  // Cukup cek keberadaan, bukan isi: paket multi-MB baru dibaca kalau DB
  // memang harus dibuat (instalasi pertama atau database hilang).
  final installed = await hasActivePackage(prefs, storage);
  var fresh = false;

  if (!installed) {
    onProgress?.call(0, 'Menghubungkan ke server…');
    final manifest = await client.manifest(translationId: translation);
    if (manifest.dbSchemaVersion < 2 ||
        manifest.dbSchemaVersion > ContentDb.contentSchemaVersion) {
      throw const ContentInstallException(
        'Versi data tidak didukung. Perbarui aplikasi.',
      );
    }
    final ok = await downloader.downloadContent(
      manifest,
      onProgress: (p) => onProgress?.call(
        p,
        'Sedang mengunduh Alkitab ${manifest.abbreviation} dari server…',
      ),
      translation: translation,
    );
    if (!ok) throw const ContentInstallException('Unduhan gagal.');

    if (!await storage.exists(
      packageKey(manifest.version, translation: translation),
    )) {
      throw const ContentInstallException('Paket tidak tersimpan.');
    }
    version = manifest.version;
    fresh = true;
  }

  onProgress?.call(1, 'Sedang memuat Alkitab…');
  DbManager manager;
  try {
    manager = await DbManager.open(
      version: version,
      packageLoader: () =>
          storage.readFile(packageKey(version, translation: translation)),
      translation: translation,
    );
  } catch (_) {
    await _discard(prefs, storage, version, translation);
    throw const ContentInstallException('Paket tidak bisa dibuka.');
  }

  // Simpan baris kitabnya: dipakai ulang oleh BibleStore dan HighlightStore
  // supaya boot tidak melakukan query daftar kitab yang sama tiga kali.
  final allBooks = await manager.content.allBooks();
  final verses = await manager.content.verseCount();
  if (allBooks.length < minContentBooks || verses < minContentVerses) {
    await manager.close();
    await _discard(prefs, storage, version, translation);
    throw ContentInstallException(
      'Paket tidak lengkap (${allBooks.length} kitab, $verses ayat).',
    );
  }

  await prefs.setString(translationIdKey, translation);
  await markInstalled(prefs, translation, version);
  if (fresh) {
    await setActiveVersion(prefs, version);
  } else {
    await activateVersion(prefs, version);
  }
  await _prunePrevious(prefs, storage, translation);

  final settings = SettingsStore(prefs)..load();
  final bible = BibleStore(manager.content);
  final highlights = HighlightStore(manager.user, manager.content);
  final lastBook = settings.lastReadBookId;
  final lastChapter = settings.lastReadChapter;
  final lastVerse = settings.lastReadVerse;
  final bookNames = {for (final b in allBooks) b.id: b.name};

  // Pemuatan awal yang tidak saling bergantung dijalankan bersamaan. Daftar
  // kitab dan pasal yang dipulihkan dilewatkan langsung supaya tidak ada query
  // ulang: dulu boot memuat pasal 1:1 lalu segera membuka pasal terakhir,
  // dan HighlightStore meng-query ulang seluruh kitab.
  await Future.wait([
    bible.loadInitial(
      allBooks,
      openBookId: lastBook > 0 ? lastBook : null,
      openChapter: lastChapter > 0 ? lastChapter : null,
    ),
    highlights.load(bookNames: bookNames),
    AudioChapterService.ensureDefaults(manager.user),
  ]);
  // Kembali ke ayat terakhir yang dibaca; tautan ayat tetap menang karena
  // VerseLinkScreen membuka ayatnya setelah ini. reopenAt() tidak query ulang
  // pasal yang sudah dimuat di atas.
  if (lastBook > 0 && lastChapter > 0) {
    await bible.reopenAt(lastBook, lastChapter, lastVerse);
  }
  final audioService = AudioService(storage);
  final chapters = AudioChapterService(
    client,
    storage,
    manager.user,
    prefs: prefs,
  );
  final switcher = ContentSwitcher(
    storage: storage,
    prefs: prefs,
    bible: bible,
    highlights: highlights,
    settings: settings,
  );
  final audioStore = AudioStore(
    audioService,
    chapters: chapters,
    nextChapterOf: bible.nextChapter,
    previousChapterOf: bible.previousChapter,
    chapterTitleOf: bible.chapterTitle,
    testamentOfBook: bible.testamentOf,
    onChapterAdvanced: (bookId, chapter) {
      unawaited(bible.open(bookId, chapter));
    },
  );
  await audioStore.refreshAvailability(translation);
  final deps = AppDeps(
    bible: bible,
    highlights: highlights,
    settings: settings,
    downloads: DownloadStore(
      client,
      downloader,
      prefs: prefs,
      user: manager.user,
    ),
    sync: SyncStore(
      SyncService(client, downloader, manager.user, prefs, storage),
    ),
    audio: audioStore,
    video: VideoStore(VideoService()),
    storage: storage,
    audioService: audioService,
    switcher: switcher,
  );
  deps.audio.init();

  // Versi lebih baru baru dipakai setelah lolos validasi di `SyncService`;
  // kegagalan di sini tidak boleh menghalangi paket yang sudah aktif.
  if (refresh) {
    unawaited(() async {
      try {
        await SyncService(
          client,
          downloader,
          manager.user,
          prefs,
          storage,
        ).checkAndApply();
        // Cakupan audio bisa berubah tanpa versi paket naik; muat ulang agar
        // tombol audio mengikuti metadata terbaru.
        await audioStore.refreshAvailability(translation);
      } catch (_) {
        // Offline atau server mati: paket aktif tetap dipakai.
      }
    }());
  }

  return deps;
}

/// Buang paket yang tidak lolos validasi supaya "Coba lagi" mengunduh ulang
/// dari nol, termasuk file DB native / IndexedDB web.
Future<void> _discard(
  SharedPreferences prefs,
  StorageService storage,
  int version,
  String translation,
) async {
  await deletePackage(storage, version, translation: translation);
  await deletePackageDb(
    DbManager.contentDbName(version, translation: translation),
  );
  await prefs.setInt(contentVersionKey, 0);
  await prefs.remove(previousVersionKey);
}

Future<void> _prunePrevious(
  SharedPreferences prefs,
  StorageService storage,
  String translation,
) async {
  final previous = prefs.getInt(previousVersionKey) ?? 0;
  final current = await activeContentVersion(prefs);
  if (previous <= 0 || previous == current) return;
  await deletePackage(storage, previous, translation: translation);
  await deletePackageDb(
    DbManager.contentDbName(previous, translation: translation),
  );
  await prefs.remove(previousVersionKey);
}
