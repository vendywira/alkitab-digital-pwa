import 'dart:typed_data';

/// Sumber byte paket konten saat DB harus dibuat pertama kali. Dibuat malas
/// supaya boot berikutnya tidak perlu membaca paket multi-MB ke memori.
typedef PackageLoader = Future<Uint8List?> Function();
