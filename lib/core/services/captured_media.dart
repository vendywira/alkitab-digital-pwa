import 'dart:typed_data';

/// Jenis media yang bisa dilampirkan ke catatan.
enum MediaKind { voice, photo, video }

/// Hasil rekam/pilih media dari perangkat.
class CapturedMedia {
  const CapturedMedia({
    required this.bytes,
    required this.name,
    required this.mime,
    this.durationMs,
  });

  final Uint8List bytes;
  final String name;
  final String mime;
  final int? durationMs;
}

/// Gagal memulai rekaman dengan pesan yang bisa langsung ditampilkan.
class CaptureException implements Exception {
  const CaptureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sesi rekam aktif (suara/video). [stop] mengembalikan hasil rekaman.
abstract class CaptureSession {
  /// Kapan rekaman mulai; dipakai untuk menghitung durasi berjalan.
  DateTime get startedAt;

  Future<CapturedMedia?> stop();

  void cancel();
}
