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

  testWidgets('geser dari tepi kanan membuka tab berikutnya', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(find.text('Cari ayat, perikop, catatan, bookmark'), findsNothing);

    await tester.dragFrom(const Offset(790, 300), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(find.text('Cari ayat, perikop, catatan, bookmark'), findsOneWidget);
  });

  testWidgets('geser di tengah layar tidak pindah tab', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.dragFrom(const Offset(400, 400), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(find.text('Cari ayat, perikop, catatan, bookmark'), findsOneWidget);
  });

  testWidgets('geser di Koleksi pindah sub-tab', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    expect(find.text('Cari catatan & tag'), findsOneWidget);

    await tester.dragFrom(const Offset(400, 460), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(find.text('Cari bookmark & tag'), findsOneWidget);
  });
}
