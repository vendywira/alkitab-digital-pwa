import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:alkitab_pwa/shared/note_markup.dart';
import 'package:alkitab_pwa/shared/widgets/verse_row.dart';

import 'harness.dart';

/// Tiap layar mockup dirender pada 390×844 (ukuran frame FigCraft).
void main() {
  Future<void> at390x844(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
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
      // Di host test (bukan web) perekaman tidak tersedia: dialog harus
      // menampilkan pesan yang jelas, bukan diam saja.
      expect(find.text('Rekam suara'), findsOneWidget);
      expect(
        find.text('Perekaman suara tidak didukung di perangkat ini.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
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

  testWidgets('highlight langsung tampil tanpa refresh', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/baca'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Pada mulanya'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('swatch-green')));
      await tester.pumpAndSettle();
      final row = tester
          .widgetList<VerseRow>(find.byType(VerseRow))
          .firstWhere((r) => r.number == 1);
      expect(row.highlighted, isTrue);
    });
  });

  testWidgets('editor: tebal tanpa penanda terlihat', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'terang pertama');
      await tester.pumpAndSettle();
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      final controller = editable.controller as NoteTextController;
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 6,
      );
      await tester.tap(find.text('B'));
      await tester.pumpAndSettle();
      expect(controller.text, 'terang pertama');
      expect(controller.serialize(), '**terang** pertama');
    });
  });

  testWidgets('bagikan membuat gambar kartu PNG', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/baca'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Berfirmanlah Allah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bagikan'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan gambar kartu'));
      await tester.pumpAndSettle();

      // Gagal membuat PNG akan memunculkan pesan khusus; penyimpanan ke
      // perangkat di host test memang tidak tersedia.
      expect(find.text('Gambar ayat gagal dibuat.'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
