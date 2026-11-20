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

  testWidgets('mode ketik menyarankan kitab lalu melengkapi input', (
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

    await tester.enterText(find.byKey(const Key('pick-input')), 'mzm 2');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pick-suggest-19')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pick-suggest-19')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byKey(const Key('pick-input')));
    expect(field.controller!.text, 'Mazmur 2');
    expect(find.text('Buka Mazmur 2'), findsOneWidget);
  });
}
