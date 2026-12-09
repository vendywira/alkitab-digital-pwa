import 'package:alkitab_pwa/features/reader/share_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tautan caption memakai slug kitab yang terbaca', () {
    expect(
      verseShareLink(translationId: 'tb', bookId: 43, chapter: 3, verse: 16),
      'https://alkitabdigital.my.id/tb/yoh/3/16',
    );
    expect(
      verseShareLink(translationId: 'ayt', bookId: 1, chapter: 1, verse: 1),
      'https://alkitabdigital.my.id/ayt/kej/1/1',
    );
    expect(
      verseShareLink(translationId: 'tb', bookId: 19, chapter: 23, verse: 1),
      'https://alkitabdigital.my.id/tb/mzm/23/1',
    );
  });

  test('tautan caption memakai rentang ayat', () {
    expect(
      verseShareLink(
        translationId: 'tb',
        bookId: 1,
        chapter: 1,
        verse: 1,
        endVerse: 3,
      ),
      'https://alkitabdigital.my.id/tb/kej/1/1-3',
    );
    // Ayat akhir yang tidak lebih besar dianggap ayat tunggal.
    expect(
      verseShareLink(
        translationId: 'tb',
        bookId: 1,
        chapter: 1,
        verse: 3,
        endVerse: 3,
      ),
      'https://alkitabdigital.my.id/tb/kej/1/3',
    );
  });
}
