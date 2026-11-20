import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Bagikan file lewat lembar berbagi sistem, sehingga bisa dikirim ke
/// WhatsApp, email, Drive, dan aplikasi lain. Return `false` bila browser /
/// perangkat tidak mendukung berbagi file.
Future<bool> shareBytesFile(
  String name,
  Uint8List bytes, {
  String mime = 'application/octet-stream',
  String? text,
}) async {
  try {
    final result = await SharePlus.instance.share(
      ShareParams(
        text: text,
        files: [
          XFile.fromData(bytes, name: name, mimeType: mime),
        ],
      ),
    );
    return result.status != ShareResultStatus.unavailable;
  } catch (_) {
    return false;
  }
}
