import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package_loader.dart';

/// drift_flutter membuka `<documents>/<dbName>.sqlite`. Isi file itu dengan byte
/// paket hanya kalau belum ada, supaya data lokal tidak tertimpa. Byte hanya
/// dibaca dari storage kalau file memang belum ada.
Future<void> writePackageIfAbsent(String dbName, PackageLoader load) async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File(p.join(dir.path, '$dbName.sqlite'));
  if (await file.exists()) return;
  final bytes = await load();
  if (bytes == null) return;
  await file.writeAsBytes(bytes, flush: true);
}

/// Hapus file DB konten supaya paket yang ditolak tidak dipakai ulang saat
/// pengguna menekan "Coba lagi".
Future<void> deletePackageDb(String dbName) async {
  final dir = await getApplicationDocumentsDirectory();
  for (final suffix in const ['', '-wal', '-shm']) {
    final file = File(p.join(dir.path, '$dbName.sqlite$suffix'));
    if (await file.exists()) await file.delete();
  }
}
