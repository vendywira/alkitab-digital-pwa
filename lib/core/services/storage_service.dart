import 'dart:typed_data';

/// Interface wajib (frontend.md §8.5). Implementasi web di storage_web.dart,
/// mobile di storage_native.dart.
abstract class StorageService {
  Future<void> saveFile(String key, Uint8List bytes);
  Future<Uint8List?> readFile(String key);
  Future<void> deleteFile(String key);

  /// Web: Blob URL. Native: `file://` path.
  Future<String> getMediaUrl(String key, {String mime = 'audio/mpeg'});

  Future<void> rename(String oldKey, String newKey);
}
