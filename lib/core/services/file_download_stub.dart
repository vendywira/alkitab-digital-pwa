import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

/// Android/iOS: serahkan file ke lembar berbagi supaya pengguna bisa
/// menyimpannya ke Files/Drive. Web memakai unduhan browser.
Future<void> saveBytesFile(
  String name,
  Uint8List bytes, {
  String mime = 'application/octet-stream',
}) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, name: name, mimeType: mime)],
    ),
  );
}

/// Android/iOS: buka pemilih file bawaan sistem untuk mengambil ZIP catatan.
Future<Uint8List?> pickFileBytes({String accept = '.zip'}) async {
  final extensions = accept
      .split(',')
      .map((e) => e.trim().replaceFirst('.', ''))
      .where((e) => e.isNotEmpty)
      .toList();
  final result = await FilePicker.platform.pickFiles(
    type: extensions.isEmpty ? FileType.any : FileType.custom,
    allowedExtensions: extensions.isEmpty ? null : extensions,
    withData: true,
  );
  return result?.files.single.bytes;
}
