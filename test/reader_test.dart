import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('reader menampilkan Kejadian 1 dan aksi ayat', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    expect(find.text('Kejadian 1'), findsOneWidget);
    expect(
      find.text('Allah menciptakan langit dan bumi'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Pada mulanya Allah menciptakan langit dan bumi.'),
      findsWidgets,
    );

    const verse4 =
        'Allah melihat bahwa terang itu baik, lalu dipisahkan-Nyalah terang itu dari gelap.';
    await tester.tap(find.text(verse4));
    await tester.pumpAndSettle();

    expect(find.text('Kejadian 1:4'), findsOneWidget);
    expect(find.text('Bookmark'), findsOneWidget);

    final before = h.deps.highlights.highlights.length;
    await tester.tap(find.byKey(const Key('swatch-yellow')));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.highlights.length, before + 1);
    expect(
      h.deps.highlights.highlights.any((x) => x.verseId == 1001004),
      isTrue,
    );
  });
}
