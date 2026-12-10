/// Status audio yang dipakai daftar ayat untuk menyorot dan menggulir ke ayat
/// yang sedang dibacakan. Implementasi nyata: `AudioStore`.
abstract class VerseAudio {
  int get activeBookId;
  int get activeChapter;
  int get activeVerse;

  /// Berubah saat pengguna minta daftar kembali ke ayat aktif.
  int get recenterToken;

  bool get followAudio;
  void setFollowAudio(bool value);
}
