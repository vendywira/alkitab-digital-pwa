import 'package:alkitab_pwa/features/reader/share_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tautan caption memakai alamat lengkap ayat', () {
    expect(
      verseShareLink(translationId: 'tb', bookId: 43, chapter: 3, verse: 16),
      'https://alkitabdigital.my.id/tb/43/3/16',
    );
    expect(
      verseShareLink(translationId: 'ayt', bookId: 1, chapter: 1, verse: 1),
      'https://alkitabdigital.my.id/ayt/1/1/1',
    );
  });
}
