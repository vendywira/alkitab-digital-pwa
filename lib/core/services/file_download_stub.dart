import 'dart:typed_data';

/// Mobile/desktop belum punya kanal simpan file di v1.
Future<void> saveBytesFile(
  String name,
  Uint8List bytes, {
  String mime = 'application/octet-stream',
}) async {
  throw UnsupportedError('Simpan file hanya tersedia di web');
}

Future<Uint8List?> pickFileBytes({String accept = '.zip'}) async => null;
