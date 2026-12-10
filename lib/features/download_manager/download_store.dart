import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mobx/mobx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/db/content_db.dart';
import '../../core/db/db_manager.dart';
import '../../core/db/user_db.dart';
import '../../core/db/package_file.dart';
import '../../core/network/api_client.dart';
import '../../core/services/content_package.dart';
import '../../core/services/download_service.dart';

part 'download_store.g.dart';

class DownloadStore = _DownloadStore with _$DownloadStore;

abstract class _DownloadStore with Store {
  _DownloadStore(this.api, this.service, {required this.prefs, this.user}) {
    activeTranslation = activeTranslationId(prefs);
    activeVersion = prefs.getInt(contentVersionKey) ?? 0;
  }

  final ApiClient api;
  final DownloadService service;

  /// DB pengguna untuk menyimpan mapping audio; null di tes lama.
  final UserDb? user;

  /// Menyimpan terjemahan aktif dan abreviasinya.
  final SharedPreferences prefs;

  @observable
  bool isLoading = false;

  @observable
  double progress = 0;

  @observable
  String? error;

  @observable
  Manifest? manifest;

  @observable
  bool done = false;

  /// Katalog dari server (`/api/translations`).
  @observable
  List<Manifest> translations = const [];

  @observable
  String activeTranslation = defaultTranslationId;

  @observable
  int activeVersion = 0;

  /// Id terjemahan yang sedang diunduh, null bila tidak ada.
  @observable
  String? downloadingId;

  /// Tandai terjemahan lokal sebagai aktif setelah [ContentSwitcher] sukses.
  @action
  void setActiveLocal(String translation, int version) {
    activeTranslation = translation;
    activeVersion = version;
  }

  @action
  Future<void> loadManifest() async {
    isLoading = true;
    error = null;
    activeTranslation = activeTranslationId(prefs);
    activeVersion = prefs.getInt(contentVersionKey) ?? 0;
    try {
      manifest = await api.manifest(translationId: activeTranslation);
      await _saveAudio(manifest!);
    } catch (e) {
      error = 'Manifest tidak bisa dimuat. Periksa koneksi.';
    } finally {
      isLoading = false;
    }
  }

  /// Ambil daftar terjemahan yang tersedia dari server.
  @action
  Future<void> loadTranslations() async {
    isLoading = true;
    error = null;
    activeTranslation = activeTranslationId(prefs);
    activeVersion = prefs.getInt(contentVersionKey) ?? 0;
    try {
      var list = await api.translations();
      if (list.isEmpty) {
        list = [await api.manifest(translationId: activeTranslation)];
      }
      translations = list;
    } catch (_) {
      // Server lama belum punya /api/translations: pakai manifest aktif saja.
      try {
        translations = [await api.manifest(translationId: activeTranslation)];
      } catch (_) {
        error = 'Daftar terjemahan tidak bisa dimuat. Periksa koneksi.';
      }
    } finally {
      isLoading = false;
    }
  }

  @action
  Future<bool> download() async {
    final m = manifest;
    if (m == null) {
      error = 'Manifest belum tersedia.';
      return false;
    }
    return downloadTranslation(m);
  }

  /// Unduh satu terjemahan, validasi isinya, lalu jadikan terjemahan aktif.
  /// Pemanggil bertanggung jawab memuat ulang aplikasi setelah berhasil.
  @action
  Future<bool> downloadTranslation(Manifest m) async {
    if (downloadingId != null) return false;
    if (m.zipUrl.isEmpty) {
      error = 'Server belum menyediakan file untuk ${m.abbreviation}.';
      return false;
    }
    downloadingId = m.translationId;
    isLoading = true;
    progress = 0;
    error = null;
    done = false;
    final storage = service.storage;
    try {
      final ok = await service.downloadContent(
        m,
        translation: m.translationId,
        onProgress: (p) => progress = p,
      );
      if (!ok) {
        error = 'Unduhan gagal atau checksum tidak cocok. Coba lagi.';
        return false;
      }
      final bytes = await storage.readFile(
        packageKey(m.version, translation: m.translationId),
      );
      if (bytes == null) {
        error = 'Paket tidak tersimpan di perangkat.';
        return false;
      }
      if (!await _usable(m, bytes)) {
        await _cleanup(m.translationId, m.version);
        error = 'Paket dari server tidak bisa dibuka. Coba lagi nanti.';
        return false;
      }

      // Ganti pointer setelah paket baru terbukti bisa dibuka.
      final oldTranslation = activeTranslation;
      final oldVersion = activeVersion;
      await markInstalled(prefs, m.translationId, m.version);
      await setActiveTranslation(prefs, m.translationId, m.version);
      await prefs.setString('translation', m.abbreviation);
      activeTranslation = m.translationId;
      activeVersion = m.version;
      // Hanya buang versi lama dari terjemahan yang sama. Terjemahan lain
      // disimpan supaya bisa dipindah-pindah tanpa mengunduh ulang.
      if (oldVersion > 0 &&
          oldVersion != m.version &&
          oldTranslation == m.translationId) {
        // Web: DB konten lama masih terbuka. IndexedDB delete menunggu koneksi
        // ditutup dan bisa menggantung; biarkan DB lama tetap ada.
        await _cleanup(oldTranslation, oldVersion, deleteDb: !kIsWeb);
      }
      done = true;
      await _saveAudio(m);
      return true;
    } catch (e) {
      error = 'Paket tidak bisa diproses: ${e.runtimeType}';
      return false;
    } finally {
      isLoading = false;
      downloadingId = null;
    }
  }

  Future<void> _saveAudio(Manifest m) async {
    final audio = m.audio;
    final db = user;
    if (audio == null || db == null) return;
    await db.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: m.translationId,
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

  Future<bool> _usable(Manifest m, Uint8List bytes) async {
    if (m.dbSchemaVersion < 2 ||
        m.dbSchemaVersion > ContentDb.contentSchemaVersion) {
      return false;
    }
    // Web: checksum + versi skema sudah cukup. Membuka kandidat lewat drift
    // bisa membuat database dengan nama tetap; kalau percobaan sebelumnya
    // meninggalkan DB kosong, initializeDatabase diabaikan dan validasi selalu
    // gagal. Paket tetap divalidasi penuh saat bootstrap setelah reload.
    if (kIsWeb) return true;
    try {
      final db = await DbManager.openContent(
        version: m.version,
        package: bytes,
        translation: m.translationId,
      );
      try {
        final books = (await db.allBooks()).length;
        final verses = await db.verseCount();
        return books >= minContentBooks && verses >= minContentVerses;
      } finally {
        await db.close();
      }
    } catch (_) {
      return false;
    }
  }

  Future<void> _cleanup(
    String translation,
    int version, {
    bool deleteDb = true,
  }) async {
    try {
      await deletePackage(service.storage, version, translation: translation);
      if (deleteDb) {
        await deletePackageDb(
          DbManager.contentDbName(version, translation: translation),
        );
      }
    } catch (_) {
      // File lama boleh tertinggal; tidak pernah dibaca lagi.
    }
  }
}
