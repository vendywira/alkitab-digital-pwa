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
}
