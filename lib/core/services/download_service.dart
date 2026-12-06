import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../network/api_client.dart';
import 'content_package.dart';
import 'storage_factory.dart';

/// Verifikasi kontrak: SHA-256 wajib cocok sebelum paket dipakai.
bool verifyChecksum(Uint8List bytes, String checksum) {
  final expected = checksum.contains(':') ? checksum.split(':').last : checksum;
  final actual = sha256.convert(bytes).toString();
  return actual.toLowerCase() == expected.trim().toLowerCase();
}

Uint8List? extractDbFromZip(Uint8List zipBytes) {
  final archive = ZipDecoder().decodeBytes(zipBytes);
  for (final file in archive) {
    if (file.isFile && file.name.toLowerCase().endsWith('.db')) {
      return Uint8List.fromList(file.content as List<int>);
    }
  }
  return null;
}

class DownloadService {
  DownloadService(this.api, this.storage, {Dio? dio}) : _dio = dio ?? api.dio;

  final ApiClient api;
  final StorageService storage;
  final Dio _dio;

  Future<bool> downloadContent(
    Manifest manifest, {
    void Function(double progress)? onProgress,
    int attempts = 3,
    String translation = defaultTranslationId,
  }) async {
    for (var attempt = 1; attempt <= attempts; attempt++) {
      try {
        final res = await _dio.get<List<int>>(
          manifest.zipUrl,
          options: Options(responseType: ResponseType.bytes),
          onReceiveProgress: (received, total) {
            if (total > 0) onProgress?.call(received / total);
          },
        );
        final bytes = Uint8List.fromList(res.data ?? const []);
        if (!verifyChecksum(bytes, manifest.zipChecksum)) {
          debugPrint('checksum tidak cocok untuk ${manifest.zipUrl}');
          continue;
        }
        final db = extractDbFromZip(bytes);
        if (db == null) {
          debugPrint('ZIP ${manifest.zipUrl} tidak berisi file .db');
          return false;
        }
        await storage.saveFile(
          packageKey(manifest.version, translation: translation),
          db,
        );
        return true;
      } on DioException catch (e) {
        debugPrint(
          'unduh ${manifest.zipUrl} gagal: '
          '${e.response?.statusCode ?? e.type.name} ${e.message}',
        );
        if (attempt == attempts) return false;
      }
    }
    return false;
  }
}
