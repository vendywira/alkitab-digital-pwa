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

    expect(find.text('Cari ayat, pasal, catatan, bookmark'), findsOneWidget);
  });

  testWidgets('geser dari tepi kanan membuka tab berikutnya', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(find.text('Cari ayat, pasal, catatan, bookmark'), findsNothing);

    await tester.dragFrom(const Offset(790, 300), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(find.text('Cari ayat, pasal, catatan, bookmark'), findsOneWidget);
  });

  testWidgets('geser di tab bar pindah ke tab kanan dan kiri', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    // Tarik ke kiri di tab bar → tab berikutnya (Cari).
    await tester.dragFrom(const Offset(400, 560), const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Cari ayat, pasal, catatan, bookmark'), findsOneWidget);

    // Tarik ke kanan di tab bar → tab sebelumnya (Baca).
    await tester.dragFrom(const Offset(400, 560), const Offset(160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Cari ayat, pasal, catatan, bookmark'), findsNothing);
  });

  testWidgets('geser di tengah layar tidak pindah tab', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();

    await tester.dragFrom(const Offset(400, 400), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(find.text('Cari ayat, pasal, catatan, bookmark'), findsOneWidget);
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
