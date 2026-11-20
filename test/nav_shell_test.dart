import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('bottom nav punya 4 tab dan pindah ke Cari', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    for (final label in ['Baca', 'Cari', 'Koleksi', 'Setelan']) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text('Cari'));
    await tester.pumpAndSettle();

    expect(find.text('Cari ayat, perikop, catatan, bookmark'), findsOneWidget);
  });
}
