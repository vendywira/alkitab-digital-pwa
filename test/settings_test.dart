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

    await tester.tap(find.text('150'));
    await tester.pumpAndSettle();
    expect(h.deps.settings.textScale, 1.5);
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
