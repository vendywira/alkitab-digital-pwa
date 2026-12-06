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
      expect(find.byKey(const Key('start-reading')), findsOneWidget);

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
      expect(find.text('Catatan'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rekaman suara'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih file audio'), findsOneWidget);
      await tester.tap(find.text('Rekam suara'));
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
      await tester.enterText(
        find.byKey(const Key('note-body')),
        'terang pertama',
      );
      await tester.pumpAndSettle();
      final editable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const Key('note-body')),
          matching: find.byType(EditableText),
        ),
      );
      final controller = editable.controller as NoteTextController;
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 6,
      );
      await tester.tap(find.byIcon(Icons.format_bold));
      await tester.pumpAndSettle();
      expect(controller.text, 'terang pertama');
      expect(controller.serialize(), '**terang** pertama');
    });
  });

  testWidgets('editor: kutipan dan panel format teks', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'kutipan ini');
      await tester.pumpAndSettle();
      final controller =
          tester
                  .widget<EditableText>(
                    find.descendant(
                      of: find.byKey(const Key('note-body')),
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
              as NoteTextController;

      await tester.tap(find.byIcon(Icons.format_quote));
      expect(controller.text, 'kutipan ini');
      expect(controller.quoteLines, [true]);
      await tester.tap(find.byIcon(Icons.format_quote));
      expect(controller.text, 'kutipan ini');
      expect(controller.quoteLines, [false]);

      // Penanda daftar kini tampil di paritnya sendiri, jadi yang diketik
      // hanya isinya; Enter melanjutkan nomornya.
      await tester.enterText(find.byKey(const Key('note-body')), 'satu');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.format_list_numbered));
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu');
      await tester.enterText(find.byKey(const Key('note-body')), 'satu\n');
      expect(controller.text, '1. satu\n2. ');

      await tester.ensureVisible(find.text('Aa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aa'));
      await tester.pumpAndSettle();
      expect(find.text('Format teks'), findsOneWidget);
      await tester.tap(find.byKey(const Key('note-family-serif')));
      tester.widget<Slider>(find.byType(Slider)).onChanged!(3);
      await tester.tap(find.byKey(const Key('note-color-red')));
      await tester.tap(find.byKey(const Key('note-align-center')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byKey(const Key('note-body'))).textAlign,
        TextAlign.center,
      );
      final saved = controller.serialize();
      expect(saved, contains('<font=serif>'));
      expect(saved, contains('<size=18>'));
      expect(saved, contains('<color=#C62828>'));
      expect(saved, contains('<align=center>'));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('editor: butir berlanjut dan level bisa dimajukan', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'satu');
      await tester.pumpAndSettle();
      final controller =
          tester
                  .widget<EditableText>(
                    find.descendant(
                      of: find.byKey(const Key('note-body')),
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
              as NoteTextController;
      await tester.tap(find.byIcon(Icons.format_list_bulleted));
      await tester.pumpAndSettle();
      expect(controller.text, '• satu');

      // Enter melanjutkan butir, teks baris kedua punya kolom isian sendiri.
      await tester.enterText(find.byKey(const Key('note-body')), 'satu\n');
      await tester.pumpAndSettle();
      expect(controller.text, '• satu\n• ');
      expect(find.byKey(const Key('note-body-1')), findsOneWidget);

      // Huruf pertama butir baru otomatis kapital.
      await tester.enterText(find.byKey(const Key('note-body-1')), 'dua');
      await tester.pumpAndSettle();
      expect(controller.text, '• satu\n• Dua');

      // Tombol majukan level hanya muncul saat daftar aktif.
      await tester.tap(find.byIcon(Icons.format_indent_increase));
      await tester.pumpAndSettle();
      expect(controller.text, '• satu\n  • Dua');

      // Penanda + level tersimpan apa adanya seperti format lama.
      expect(controller.serialize(), '• satu\n  • Dua');
    });
  });

  testWidgets('editor: baris biasa tidak ikut menjorok seperti daftar', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    final id = await h.user.saveNote(
      verseId: 0,
      body: '• satu\n  • anak\nbiasa',
    );
    await h.deps.highlights.load();
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/$id'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      final listX = tester.getTopLeft(find.byKey(const Key('note-body'))).dx;
      final childX = tester.getTopLeft(find.byKey(const Key('note-body-1'))).dx;
      final plainX = tester.getTopLeft(find.byKey(const Key('note-body-2'))).dx;
      // Anak menjorok lebih jauh; baris biasa rata kiri tanpa parit penanda.
      expect(childX, greaterThan(listX));
      expect(plainX, lessThan(listX));

      // Huruf pertama butir/nomor kapital otomatis, baris biasa tidak.
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('note-body')))
            .textCapitalization,
        TextCapitalization.sentences,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('note-body-2')))
            .textCapitalization,
        TextCapitalization.none,
      );
    });
  });

  testWidgets('detail catatan dibuka mode baca, edit lewat tombol Edit', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      final note = h.deps.highlights.notes.firstWhere(
        (n) => n.verseId == 1001003,
      );
      await tester.pumpWidget(h.app('/catatan/${note.id}'));
      await tester.pumpAndSettle();

      // Mode baca: isi tampil sebagai teks berformat, bukan kolom isian.
      expect(find.byKey(const Key('note-body')), findsNothing);
      expect(find.text('Simpan'), findsNothing);
      expect(find.text('+ Tag'), findsNothing);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('#penciptaan'), findsOneWidget);
      final view = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(view.textSpan!.toPlainText(), contains('Terang pertama'));

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('note-body')), findsOneWidget);
      expect(find.byKey(const Key('note-title')), findsOneWidget);
      expect(find.text('Simpan'), findsOneWidget);
      expect(find.text('+ Tag'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('note-body')),
        'isi yang diperbarui',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Kembali ke mode baca dan tetap di layar detail.
      expect(find.byKey(const Key('note-body')), findsNothing);
      expect(find.text('Edit'), findsOneWidget);
      final updated = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      expect(updated.textSpan!.toPlainText(), 'isi yang diperbarui');
      expect(find.text('Catatan'), findsOneWidget);
      expect(tester.takeException(), isNull);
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
