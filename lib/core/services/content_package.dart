import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'storage_service.dart';

/// Versi paket konten yang sedang AKTIF, bukan versi terbaru di server.
const String contentVersionKey = 'content_version';

/// Terjemahan yang sedang aktif; `tb` memakai nama file lama supaya instalasi
/// yang sudah ada tidak perlu mengunduh ulang.
const String translationIdKey = 'content_translation';
const String defaultTranslationId = 'tb';

/// Syarat paket dianggap utuh: TB penuh 66 kitab, 31.102 ayat.
const int minContentBooks = 66;
const int minContentVerses = 30000;

/// Versi yang dipakai sebelum [contentVersionKey] naik; dihapus saat boot
/// berikutnya supaya paket lama tidak menumpuk.
const String previousVersionKey = 'content_previous_version';

String activeTranslationId(SharedPreferences prefs) =>
    prefs.getString(translationIdKey) ?? defaultTranslationId;

String packageKey(int version, {String translation = defaultTranslationId}) =>
    translation == defaultTranslationId
    ? 'content_v$version.db'
    : 'content_${translation}_v$version.db';

/// Terjemahan yang sudah pernah diunduh -> versi paketnya.
const String installedTranslationsKey = 'installed_translations';

Map<String, int> installedTranslations(SharedPreferences prefs) {
  final raw = prefs.getString(installedTranslationsKey);
  if (raw == null || raw.isEmpty) return {};
  try {
    final json = jsonDecode(raw);
    if (json is! Map) return {};
    return {
      for (final e in json.entries)
        if (e.value is num) '${e.key}': (e.value as num).toInt(),
    };
  } catch (_) {
    return {};
  }
}

Future<void> markInstalled(
  SharedPreferences prefs,
  String translation,
  int version,
) async {
  final map = installedTranslations(prefs)..[translation] = version;
  await prefs.setString(installedTranslationsKey, jsonEncode(map));
}

Future<void> unmarkInstalled(
  SharedPreferences prefs,
  String translation,
) async {
  final map = installedTranslations(prefs)..remove(translation);
  await prefs.setString(installedTranslationsKey, jsonEncode(map));
}

/// Tetapkan terjemahan + versinya sebagai konten aktif.
Future<void> setActiveTranslation(
  SharedPreferences prefs,
  String translation,
  int version,
) async {
  await prefs.setString(translationIdKey, translation);
  await prefs.setInt(contentVersionKey, version);
  await prefs.remove(previousVersionKey);
}

Future<int> activeContentVersion(SharedPreferences prefs) async =>
    prefs.getInt(contentVersionKey) ?? 0;

Future<Uint8List?> activePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version <= 0) return null;
  return storage.readFile(
    packageKey(version, translation: activeTranslationId(prefs)),
  );
}

/// Apakah paket aktif tersimpan, tanpa memuat isinya ke memori.
Future<bool> hasActivePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version <= 0) return false;
  return storage.exists(
    packageKey(version, translation: activeTranslationId(prefs)),
  );
}

/// Hanya menaikkan pointer; versi lama tidak pernah menimpa yang aktif.
Future<void> activateVersion(SharedPreferences prefs, int version) async {
  final current = await activeContentVersion(prefs);
  if (version <= current) return;
  await prefs.setInt(previousVersionKey, current);
  await prefs.setInt(contentVersionKey, version);
}

/// Menetapkan pointer apa adanya (boleh turun). Dipakai saat instalasi pertama:
/// pointer lama tidak punya paket yang bisa dipakai.
Future<void> setActiveVersion(SharedPreferences prefs, int version) async {
  final current = await activeContentVersion(prefs);
  if (current != version) await prefs.setInt(previousVersionKey, current);
  await prefs.setInt(contentVersionKey, version);
}

/// Dipakai dua arah: menerima versi baru dari server, dan menurunkan paket hasil
/// instalasi.
Future<void> savePackage(
  SharedPreferences prefs,
  StorageService storage,
  int version,
  Uint8List bytes, {
  String translation = defaultTranslationId,
}) async {
  await storage.saveFile(packageKey(version, translation: translation), bytes);
  await activateVersion(prefs, version);
}

/// Menghapus blob satu versi. Sisa versi lain tidak pernah dibaca, jadi
/// pembersihannya cukup dilakukan saat versi itu digantikan.
Future<void> deletePackage(
  StorageService storage,
  int version, {
  String translation = defaultTranslationId,
}) async {
  await storage.deleteFile(packageKey(version, translation: translation));
}

Future<void> clearActivePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version > 0) {
    await deletePackage(
      storage,
      version,
      translation: activeTranslationId(prefs),
    );
  }
  await prefs.setInt(contentVersionKey, 0);
}
