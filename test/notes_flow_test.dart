import 'package:alkitab_pwa/core/services/package_service.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('koleksi: pilih, hapus, urungkan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan Saya'), findsOneWidget);
    expect(h.deps.highlights.notes.length, 4);
    expect(find.text('Tekan lama kartu untuk memilih'), findsOneWidget);

    final firstCard = find.textContaining('Terang pertama adalah');
    await tester.longPress(firstCard);
    await tester.pumpAndSettle();

    expect(find.text('1 dipilih'), findsOneWidget);

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('1 catatan dihapus'), findsOneWidget);
    expect(h.deps.highlights.notes.length, 3);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.notes.length, 4);
  });

  test('buildPackageBytes menghasilkan ZIP berisi catatan.json', () async {
    final h = await makeHarness();
    addTearDown(h.close);

    final ids = h.deps.highlights.notes.take(2).map((n) => n.id).toList();
    final package = PackageService(h.user);
    final bytes = await package.buildPackageBytes(ids);
    final archive = ZipDecoder().decodeBytes(bytes);

    expect(archive.files.any((f) => f.name == 'catatan.json'), isTrue);
    expect(bytes.length, greaterThan(10));
  });
}
