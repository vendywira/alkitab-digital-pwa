import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('pilih ayat mode ketik mem-parse referensi', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-picker')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ketik'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('pick-input')), 'yoh 3:16-18');
    await tester.pumpAndSettle();

    expect(find.text('Yohanes 3:16–18'), findsOneWidget);
    expect(find.text('3 ayat'), findsOneWidget);
    expect(find.text('Buka Yohanes 3:16–18'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('pick-input')), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Buka —'), findsOneWidget);
  });

  testWidgets('mode ketik menyarankan kitab dan input bisa dilanjutkan', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ketik'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('pick-input')), 'sam');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick-suggest-9')), findsOneWidget);
    expect(find.byKey(const Key('pick-suggest-10')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pick-suggest-10')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byKey(const Key('pick-input')));
    expect(field.controller!.text, '2 Samuel ');
    // Tidak ada teks terseleksi: kursor di akhir supaya ketikan menambah.
    expect(field.controller!.selection.isCollapsed, isTrue);
    expect(field.controller!.selection.baseOffset, '2 Samuel '.length);
    // Nama kitab saja default ke pasal 1 ayat 1.
    expect(find.text('Buka 2 Samuel 1:1'), findsOneWidget);

    // Pasal & ayat tetap bisa diketik setelah saran dipilih.
    await tester.enterText(find.byKey(const Key('pick-input')), '2 Samuel 2:3');
    await tester.pumpAndSettle();
    expect(find.text('Buka 2 Samuel 2:3'), findsOneWidget);
  });

  testWidgets('saran mempertahankan pasal yang sudah diketik', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ketik'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('pick-input')), 'samuel 2');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pick-suggest-9')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byKey(const Key('pick-input')));
    expect(field.controller!.text, '1 Samuel 2');
    expect(field.controller!.selection.isCollapsed, isTrue);
    expect(field.controller!.selection.baseOffset, '1 Samuel 2'.length);
    expect(find.text('Buka 1 Samuel 2'), findsOneWidget);
  });
}
