import 'package:alkitab_pwa/app/routes/router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mengenali fragmen tautan ayat', () {
    expect(verseLinkLocation('/ayat/43/3/16'), '/ayat/43/3/16');
    expect(verseLinkLocation('/ayat/1/150/6'), '/ayat/1/150/6');
  });

  test('mengabaikan fragmen lain', () {
    expect(verseLinkLocation('/baca'), isNull);
    expect(verseLinkLocation(''), isNull);
    expect(verseLinkLocation('/ayat/43/3'), isNull);
    expect(verseLinkLocation('/ayat/tb/43/3/16'), isNull);
    expect(verseLinkLocation('/ayat/100/3/16'), isNull);
  });

  test('membaca titipan halaman berbagi', () {
    expect(verseLinkFromKey('43/3/16'), '/ayat/43/3/16');
    expect(verseLinkFromKey('1/150/6'), '/ayat/1/150/6');
    expect(verseLinkFromKey('43/3'), isNull);
    expect(verseLinkFromKey('tb/43/3/16'), isNull);
    expect(verseLinkFromKey('x/3/16'), isNull);
  });
}
