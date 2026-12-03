import 'package:alkitab_pwa/core/services/audio_chapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const timings = [
    VerseTiming(verse: 1, begin: 10, end: 20),
    VerseTiming(verse: 2, begin: 20, end: 35),
    VerseTiming(verse: 3, begin: 35, end: 40),
  ];

  test('sebelum ayat pertama memakai ayat pertama', () {
    expect(verseAt(const Duration(seconds: 5), timings), 1);
  });

  test('di dalam interval mengembalikan ayat itu', () {
    expect(verseAt(const Duration(seconds: 25), timings), 2);
  });

  test('batas end berpindah ke ayat berikutnya', () {
    expect(verseAt(const Duration(seconds: 20), timings), 2);
  });

  test('setelah akhir mengembalikan null', () {
    expect(verseAt(const Duration(seconds: 40), timings), isNull);
  });

  test('daftar kosong mengembalikan null', () {
    expect(verseAt(const Duration(seconds: 1), const []), isNull);
  });

  test('json bolak-balik utuh', () {
    final chapter = AudioChapter(audioUrl: 'https://x/a.mp3', verses: timings);
    final round = AudioChapter.fromJson(chapter.toJson());
    expect(round.audioUrl, chapter.audioUrl);
    expect(round.verses.length, 3);
    expect(round.verses[1].begin, 20);
  });
}
