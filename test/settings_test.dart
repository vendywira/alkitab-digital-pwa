import 'package:alkitab_pwa/app/scope.dart';
import 'package:alkitab_pwa/core/services/pwa_install.dart';
import 'package:alkitab_pwa/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

Widget _settings(Harness h, {PwaPlatform? platform, bool? installed}) {
  final d = h.deps;
  return AppScope(
    bible: d.bible,
    highlights: d.highlights,
    settings: d.settings,
    downloads: d.downloads,
    sync: d.sync,
    audio: d.audio,
    video: d.video,
    storage: d.storage,
    audioService: d.audioService,
    switcher: d.switcher,
    child: MaterialApp(
      home: SettingsScreen(platform: platform, installed: installed),
    ),
  );
}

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

  testWidgets('setelan: baris pasang aplikasi sesuai platform/status', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(_settings(h, platform: PwaPlatform.android));
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsOneWidget);
    expect(find.text('Android'), findsOneWidget);

    await tester.pumpWidget(_settings(h, platform: PwaPlatform.ios));
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsOneWidget);
    expect(find.text('iPhone'), findsOneWidget);

    await tester.pumpWidget(
      _settings(h, platform: PwaPlatform.android, installed: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsNothing);

    await tester.pumpWidget(_settings(h, platform: PwaPlatform.desktop));
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsNothing);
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
