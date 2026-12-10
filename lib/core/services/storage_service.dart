import 'dart:typed_data';

/// Interface wajib (frontend.md §8.5). Implementasi web di storage_web.dart,
/// mobile di storage_native.dart.
abstract class StorageService {
  Future<void> saveFile(String key, Uint8List bytes);
  Future<Uint8List?> readFile(String key);

  /// Apakah file ada, tanpa membaca/memuat isinya. Dipakai saat boot supaya
  /// paket konten multi-MB tidak perlu masuk memori kalau DB sudah terbuka.
  Future<bool> exists(String key);

  Future<void> deleteFile(String key);

  /// Web: Blob URL. Native: `file://` path.
  ///
  /// [duration], bila diketahui, dipakai web untuk menambal header WebM yang
  /// tak menyimpan durasi (agar timeline & seek berfungsi). File asli utuh.
  Future<String> getMediaUrl(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  });

  Future<void> rename(String oldKey, String newKey);
}
