import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';

/// Web tidak punya file DB: byte paket diserahkan lewat
/// `DriftWebOptions.initializeDatabase` saat database belum ada.
Future<void> writePackageIfAbsent(String dbName, Uint8List bytes) async {}

/// Hapus database IndexedDB milik drift. Wajib dipanggil setelah koneksi
/// ditutup, kalau tidak penghapusan menunggu selamanya (blocked).
Future<void> deletePackageDb(String dbName) async {
  await idbFactoryBrowser.deleteDatabase(dbName);
}
