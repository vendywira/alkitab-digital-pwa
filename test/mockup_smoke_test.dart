import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// Tiap layar mockup dirender pada 390×844 (ukuran frame FigCraft).
void main() {
  Future<void> at390x844(WidgetTester tester, Future<void> Function() body) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await body();
  }

  testWidgets('semua tab + onboarding muat di 390x844', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/onboarding'));
      await tester.pumpAndSettle();
      expect(find.text('Mulai Membaca'), findsOneWidget);

      for (final route in ['/baca', '/cari', '/koleksi', '/setelan']) {
        await tester.pumpWidget(h.app(route));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: route);
      }
    });
  });

  testWidgets('sheet aksi, pilih ayat, bagikan, editor muat', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/baca'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Berfirmanlah Allah'));
      await tester.pumpAndSettle();
      expect(find.text('Warna highlight'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Bagikan'));
      await tester.pumpAndSettle();
      expect(find.text('Latar kartu'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('×'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open-picker')));
      await tester.pumpAndSettle();
      expect(find.text('Jelajahi'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('×'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Catatan ·'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('+ Lampiran'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rekaman suara'));
      await tester.pumpAndSettle();
      expect(find.text('Rekaman suara'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('highlight dari sheet tersimpan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/baca'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Pada mulanya'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('swatch-green')));
      await tester.pumpAndSettle();
      expect(
        h.deps.highlights.highlights.any((e) => e.verseId == 1001001),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
