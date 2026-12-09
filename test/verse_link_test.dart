import 'package:alkitab_pwa/app/routes/router.dart';
import 'package:alkitab_pwa/core/db/book_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mengenali fragmen tautan ayat', () {
    expect(verseLinkLocation('/ayat/yoh/3/16'), '/ayat/yoh/3/16');
    expect(verseLinkLocation('/ayat/mzm/23/1'), '/ayat/mzm/23/1');
    expect(verseLinkLocation('/ayat/1sa/1/1'), '/ayat/1sa/1/1');
    // Format lama dengan nomor kitab tetap diterima.
    expect(verseLinkLocation('/ayat/43/3/16'), '/ayat/43/3/16');
  });

  test('mengenali fragmen tautan rentang ayat', () {
    expect(verseLinkLocation('/ayat/kej/1/1-3'), '/ayat/kej/1/1-3');
    expect(verseLinkLocation('/ayat/yoh/3/16-18'), '/ayat/yoh/3/16-18');
    expect(verseLinkLocation('/ayat/1sa/1/1-1'), '/ayat/1sa/1/1-1');
  });

  test('mengabaikan fragmen lain', () {
    expect(verseLinkLocation('/baca'), isNull);
    expect(verseLinkLocation(''), isNull);
    expect(verseLinkLocation('/ayat/yoh/3'), isNull);
    expect(verseLinkLocation('/ayat/100/3/16'), isNull);
    // Rentang terbalik atau ayat nol ditolak.
    expect(verseLinkLocation('/ayat/kej/1/3-1'), isNull);
    expect(verseLinkLocation('/ayat/kej/1/0-3'), isNull);
    expect(verseLinkLocation('/ayat/kej/1/1-'), isNull);
  });

  test('membaca titipan halaman berbagi', () {
    expect(verseLinkFromKey('mzm/23/1'), '/ayat/mzm/23/1');
    expect(verseLinkFromKey('43/3/16'), '/ayat/43/3/16');
    expect(verseLinkFromKey('kej/1/1-3'), '/ayat/kej/1/1-3');
    expect(verseLinkFromKey('yoh/3'), isNull);
    expect(verseLinkFromKey('mzm/23/1/2'), isNull);
  });

  test('slug kitab dua arah', () {
    expect(canonBookSlugs.length, 66);
    expect(bookOrderFromSlug('mzm'), 19);
    expect(bookOrderFromSlug('yoh'), 43);
    expect(bookOrderFromSlug('1sa'), 9);
    expect(bookOrderFromSlug('xyz'), isNull);
    expect(bookSlugOf(43), 'yoh');
    expect(bookSlugOf(67), isNull);
  });
}
