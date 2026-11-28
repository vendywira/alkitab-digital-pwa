import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('setelan: mode gelap dan ukuran teks', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/setelan'));
    await tester.pumpAndSettle();

    expect(find.text('Terjemahan default'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dark-toggle')));
    await tester.pumpAndSettle();
    expect(h.deps.settings.darkMode, isTrue);

    expect(find.text('100%'), findsOneWidget);

    await tester.tap(find.byKey(const Key('text-larger')));
    await tester.pumpAndSettle();
    expect(h.deps.settings.textScale, closeTo(1.05, 0.001));
    // UI setelan ikut berubah tanpa pindah layar.
    expect(find.text('105%'), findsOneWidget);

    await tester.tap(find.byKey(const Key('text-smaller')));
    await tester.pumpAndSettle();
    expect(h.deps.settings.textScale, closeTo(1.0, 0.001));
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('undo delete mengembalikan tag', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    final note = h.deps.highlights.notes.first;
    final tagIds = (h.deps.highlights.tagsByNote[note.id] ?? []).length;
    h.deps.highlights.toggleSelect(note.id);
    await h.deps.highlights.deleteSelected();
    expect(h.deps.highlights.notes.length, 3);
    await h.deps.highlights.undoDelete();
    expect(h.deps.highlights.notes.length, 4);
    expect(h.deps.highlights.tagsByNote[note.id]?.length, tagIds);
  });
}
