import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:shared_preferences/shared_preferences.dart';

import '../db/content_db.dart';
import '../db/db_manager.dart';
import '../db/package_file.dart';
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
    final translation = activeTranslationId(prefs);
    try {
      final manifest = await api.manifest(translationId: translation);
      // Metadata audio bisa berubah tanpa versi konten naik; simpan supaya
      // cakupan perjanjian/kitab di UI ikut terbarui.
      await _saveAudio(manifest);
      if (manifest.dbSchemaVersion < 2 ||
          manifest.dbSchemaVersion > ContentDb.contentSchemaVersion) {
        await userDb.logSync(
          local,
          manifest.version,
          'failed',
          'schema ${manifest.dbSchemaVersion} tidak didukung',
        );
        return SyncOutcome.failed;
      }
      if (manifest.version == local) return SyncOutcome.upToDate;
      if (manifest.version < local) return SyncOutcome.serverOlder;

      final ok = await download.downloadContent(
        manifest,
        onProgress: onProgress,
        translation: translation,
      );
      final bytes = ok
          ? await storage.readFile(
              packageKey(manifest.version, translation: translation),
            )
          : null;

      // Checksum hanya membuktikan byte utuh, bukan isi DB. Paket yang tidak
      // bisa dipakai dibuang sebelum pointer bergerak.
      if (bytes == null ||
          !await _usable(manifest.version, bytes, translation)) {
        if (bytes != null) {
          await deletePackage(
            storage,
            manifest.version,
            translation: translation,
          );
        }
        await deletePackageDb(
          DbManager.contentDbName(manifest.version, translation: translation),
        );
        await userDb.logSync(
          local,
          manifest.version,
          'failed',
          'checksum/isi paket tidak valid',
        );
        return SyncOutcome.failed;
      }

      final swapped = await swapContentVersion(
        prefs,
        candidate: manifest.version,
        validate: (v) async =>
            await storage.readFile(packageKey(v, translation: translation)) !=
            null,
      );

      await userDb.logSync(
        local,
        manifest.version,
        swapped ? 'downloaded' : 'failed',
        swapped ? 'paket tersimpan + isi valid' : 'gagal memindah pointer',
      );
      return swapped ? SyncOutcome.downloaded : SyncOutcome.failed;
    } catch (e) {
      await userDb.logSync(local, -1, 'failed', e.toString());
      return SyncOutcome.failed;
    }
  }

  Future<void> _saveAudio(Manifest manifest) async {
    final audio = manifest.audio;
    if (audio == null) return;
    await userDb.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: manifest.translationId,
        audioId: audio.id,
        name: audio.name,
        baseUrl: audio.baseUrl,
        karaokeVersion: audio.karaokeVersion,
        hasTimings: Value(audio.hasTimings),
        testaments: Value(audio.testaments.join(',')),
        books: Value(audio.books.join(',')),
      ),
    );
  }

  Future<bool> _usable(int version, Uint8List bytes, String translation) async {
    ContentDb? db;
    try {
      db = await DbManager.openContent(
        version: version,
        package: bytes,
        translation: translation,
      );
      final books = (await db.allBooks()).length;
      final verses = await db.verseCount();
      return books >= minContentBooks && verses >= minContentVerses;
    } catch (_) {
      return false;
    } finally {
      await db?.close();
    }
  }
}
