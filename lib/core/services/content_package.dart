import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'storage_service.dart';

/// Versi paket konten yang sedang AKTIF, bukan versi terbaru di server.
const String contentVersionKey = 'content_version';

/// Syarat paket dianggap utuh: TB penuh 66 kitab, 31.102 ayat.
const int minContentBooks = 66;
const int minContentVerses = 30000;

/// Versi yang dipakai sebelum [contentVersionKey] naik; dihapus saat boot
/// berikutnya supaya paket lama tidak menumpuk.
const String previousVersionKey = 'content_previous_version';

String packageKey(int version) => 'content_v$version.db';

Future<int> activeContentVersion(SharedPreferences prefs) async =>
    prefs.getInt(contentVersionKey) ?? 0;

Future<Uint8List?> activePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version <= 0) return null;
  return storage.readFile(packageKey(version));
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
  Uint8List bytes,
) async {
  await storage.saveFile(packageKey(version), bytes);
  await activateVersion(prefs, version);
}

/// Menghapus blob satu versi. Sisa versi lain tidak pernah dibaca, jadi
/// pembersihannya cukup dilakukan saat versi itu digantikan.
Future<void> deletePackage(StorageService storage, int version) async {
  await storage.deleteFile(packageKey(version));
}

Future<void> clearActivePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version > 0) await deletePackage(storage, version);
  await prefs.setInt(contentVersionKey, 0);
}
