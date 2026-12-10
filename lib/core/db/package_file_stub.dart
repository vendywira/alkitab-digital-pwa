import 'package:idb_shim/idb_browser.dart';

import 'package_loader.dart';

/// Web tidak punya file DB: byte paket diserahkan lewat
/// `DriftWebOptions.initializeDatabase` saat database belum ada.
Future<void> writePackageIfAbsent(String dbName, PackageLoader load) async {}

/// Hapus database IndexedDB milik drift. Wajib dipanggil setelah koneksi
/// ditutup, kalau tidak penghapusan menunggu selamanya (blocked).
Future<void> deletePackageDb(String dbName) async {
  await idbFactoryBrowser.deleteDatabase(dbName);
}
