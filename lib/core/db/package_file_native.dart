import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// drift_flutter membuka `<documents>/<dbName>.sqlite`. Isi file itu dengan byte
/// paket hanya kalau belum ada, supaya data lokal tidak tertimpa.
Future<void> writePackageIfAbsent(String dbName, Uint8List bytes) async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File(p.join(dir.path, '$dbName.sqlite'));
  if (await file.exists()) return;
  await file.writeAsBytes(bytes, flush: true);
}
