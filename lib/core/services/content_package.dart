import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'storage_service.dart';

/// Versi paket konten yang sedang AKTIF, bukan versi terbaru di server.
const String contentVersionKey = 'content_version';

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

/// Dipakai dua arah: menerima versi baru dari server, dan menurunkan paket hasil
/// instalasi. Pointer tidak pernah turun.
Future<void> savePackage(
  SharedPreferences prefs,
  StorageService storage,
  int version,
  Uint8List bytes,
) async {
  await storage.saveFile(packageKey(version), bytes);
  final current = await activeContentVersion(prefs);
  if (version > current) await prefs.setInt(contentVersionKey, version);
}

/// Paket versi lain sengaja dibiarkan: [StorageService] tidak punya operasi
/// list, dan sisa file tidak pernah dibaca.
Future<void> clearActivePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version > 0) await storage.deleteFile(packageKey(version));
  await prefs.setInt(contentVersionKey, 0);
}
