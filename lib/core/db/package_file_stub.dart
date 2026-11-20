import 'dart:typed_data';

/// Web tidak punya file DB: byte paket diserahkan lewat
/// `DriftWebOptions.initializeDatabase`.
Future<void> writePackageIfAbsent(String dbName, Uint8List bytes) async {}
