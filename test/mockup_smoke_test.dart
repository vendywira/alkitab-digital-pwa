import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  testWidgets('editor: undo dan redo ketikan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'pertama');
      await tester.pumpAndSettle();
      // Tutup grup ketikan supaya "pertama" menjadi titik undo.
      await tester.pump(const Duration(milliseconds: 800));
      await tester.enterText(
        find.byKey(const Key('note-body')),
        'pertama kedua',
      );
      await tester.pumpAndSettle();

      TextEditingController bodyController() => tester
          .widget<TextField>(find.byKey(const Key('note-body')))
          .controller!;
      expect(bodyController().text, 'pertama kedua');

      await tester.tap(find.byKey(const Key('note-undo')));
      await tester.pumpAndSettle();
      expect(bodyController().text, 'pertama');

      await tester.tap(find.byKey(const Key('note-redo')));
      await tester.pumpAndSettle();
      expect(bodyController().text, 'pertama kedua');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('editor: pintasan keyboard undo dan redo', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'pertama');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.enterText(
        find.byKey(const Key('note-body')),
        'pertama kedua',
      );
      await tester.pumpAndSettle();

      String bodyText() => tester
          .widget<TextField>(find.byKey(const Key('note-body')))
          .controller!
          .text;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(bodyText(), 'pertama');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(bodyText(), 'pertama kedua');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('editor: undo memulihkan format tebal', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'tebal uji');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 800));
      final controller = tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const Key('note-body')),
              matching: find.byType(EditableText),
            ),
          )
          .controller as NoteTextController;
      controller.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 5,
      );
      await tester.tap(find.byIcon(Icons.format_bold));
      await tester.pumpAndSettle();
      expect(controller.serialize(), '**tebal** uji');

      await tester.tap(find.byKey(const Key('note-undo')));
      await tester.pumpAndSettle();
      final restored = tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const Key('note-body')),
              matching: find.byType(EditableText),
            ),
          )
          .controller as NoteTextController;
      expect(restored.serialize(), 'tebal uji');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('editor: undo perubahan panel format', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'format uji');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 800));

      await tester.ensureVisible(find.text('Aa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aa'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('note-align-center')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();

      NoteTextController bodyController() => tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const Key('note-body')),
              matching: find.byType(EditableText),
            ),
          )
          .controller as NoteTextController;
      expect(bodyController().serialize(), contains('<align=center>'));

      await tester.tap(find.byKey(const Key('note-undo')));
      await tester.pumpAndSettle();
      expect(
        bodyController().serialize(),
        isNot(contains('<align=center>')),
      );
      expect(tester.takeException(), isNull);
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

  testWidgets('editor: kursor tetap saat tombol daftar/kutipan ditekan', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('note-body')),
        'satu dua tiga',
      );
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
      controller.selection = const TextSelection.collapsed(offset: 4);
      await tester.pump();

      await tester.tap(find.byIcon(Icons.format_list_bulleted));
      await tester.pumpAndSettle();
      expect(controller.text, '• satu dua tiga');
      // Kursor tetap di posisi semula (bergeser oleh penanda) dan isian
      // masih siap diketik tanpa perlu menyentuh baris lagi.
      expect(controller.selection.baseOffset, 4 + 2);
      // Koneksi input harus tetap terbuka: tanpa itu kursor tidak berkedip
      // dan ketikan berikutnya tidak masuk walau fokus masih ada.
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('note-body')))
            .focusNode
            ?.hasFocus,
        isTrue,
      );

      // Tombol kutipan juga tidak melepas kursor di baris daftar.
      await tester.ensureVisible(find.byIcon(Icons.format_quote));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.format_quote));
      await tester.pumpAndSettle();
      expect(controller.quoteLines, [true]);
      expect(controller.selection.baseOffset, 6);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('note-body')))
            .focusNode
            ?.hasFocus,
        isTrue,
      );

      // Melepas butir mengembalikan ke isian biasa tanpa kehilangan kursor.
      await tester.tap(find.byIcon(Icons.format_quote));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byIcon(Icons.format_list_bulleted));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.format_list_bulleted));
      await tester.pumpAndSettle();
      expect(controller.text, 'satu dua tiga');
      expect(controller.selection.baseOffset, 4);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('note-body')))
            .focusNode
            ?.hasFocus,
        isTrue,
      );
    });
  });

  testWidgets('editor: kutipan multiline lanjut dan berakhir', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru?verseId=1001003'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'kutip');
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
      await tester.pumpAndSettle();
      expect(controller.quoteLines, [true]);

      // Kutipan tetap satu kolom isian, jadi kursor tidak berpindah/lepas
      // saat tombol Kutipan ditekan.
      expect(find.byKey(const Key('note-body-1')), findsNothing);

      // Enter melanjutkan kutipan ke baris baru, seperti daftar.
      await tester.enterText(find.byKey(const Key('note-body')), 'kutip\n');
      await tester.pumpAndSettle();
      expect(controller.text, 'kutip\n');
      expect(controller.quoteLines, [true, true]);

      await tester.enterText(
        find.byKey(const Key('note-body')),
        'kutip\nlanjutan',
      );
      await tester.pumpAndSettle();
      expect(controller.text, 'kutip\nlanjutan');
      expect(controller.quoteLines, [true, true]);

      // Enter di baris kutipan kosong mengakhiri kutipan tanpa baris baru.
      await tester.enterText(find.byKey(const Key('note-body')), 'kutip\n');
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'kutip\n\n');
      await tester.pumpAndSettle();
      expect(controller.text, 'kutip\n');
      expect(controller.quoteLines, [true, false]);

      // Baris setelah kutipan diakhiri kembali jadi teks biasa.
      await tester.enterText(
        find.byKey(const Key('note-body')),
        'kutip\nbiasa',
      );
      await tester.pumpAndSettle();
      expect(controller.serialize(), '> kutip\nbiasa');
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

      // Tombol level hanya muncul saat daftar aktif, dan langsung terlihat
      // di layar ponsel tanpa perlu Tab atau menggeser toolbar.
      expect(
        find.byIcon(Icons.format_indent_increase).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byIcon(Icons.format_indent_decrease).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.format_indent_increase));
      await tester.pumpAndSettle();
      expect(controller.text, '• satu\n  • Dua');

      // Penanda + level tersimpan apa adanya seperti format lama.
      expect(controller.serialize(), '• satu\n  • Dua');
    });
  });

  testWidgets('editor: Enter pada butir kosong tetap menyisakan kursor', (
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

      // Enter melanjutkan butir, lalu Enter lagi pada butir kosong menutup
      // daftar. Fokus dan kursor harus tetap ada di baris terakhir.
      NoteTextController fieldController(String key) =>
          tester
                  .widget<EditableText>(
                    find.descendant(
                      of: find.byKey(Key(key)),
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
              as NoteTextController;
      void pressEnterOn(String key) {
        final field = fieldController(key);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: '${field.text}\n',
            selection: TextSelection.collapsed(
              offset: field.text.length + 1,
            ),
          ),
        );
      }

      pressEnterOn('note-body');
      await tester.pumpAndSettle();
      expect(controller.text, '• satu\n• ');
      expect(find.byKey(const Key('note-body-1')), findsOneWidget);

      pressEnterOn('note-body-1');
      await tester.pumpAndSettle();
      expect(controller.text, '• satu\n');
      expect(controller.selection.isValid, isTrue);
      final active = tester
          .widget<TextField>(find.byKey(const Key('note-body-1')))
          .focusNode!;
      expect(active.hasFocus, isTrue);
      expect(fieldController('note-body-1').selection.isValid, isTrue);
      expect(
        fieldController('note-body-1').selection.baseOffset,
        fieldController('note-body-1').text.length,
      );
      // Kolom isian tidak boleh dibuat ulang saat penanda dilepas: koneksi
      // input tetap terbuka dan ketikan berikutnya masuk ke baris itu.
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'lanjut',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.text, '• satu\nlanjut');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('editor: butir kosong yang langsung diakhiri tetap berfokus', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await at390x844(tester, () async {
      await tester.pumpWidget(h.app('/catatan/baru'));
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
      controller.selection = const TextSelection.collapsed(offset: 0);
      await tester.tap(find.byIcon(Icons.format_list_bulleted));
      await tester.pumpAndSettle();
      expect(controller.text, '• ');

      final line =
          tester
                  .widget<EditableText>(
                    find.descendant(
                      of: find.byKey(const Key('note-body')),
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
              as NoteTextController;
      expect(line.text, '');

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '\n',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pumpAndSettle();

      // Daftar kosong berakhir; tampilan kembali ke kolom biasa dan kursor
      // tetap di kolom itu.
      final field = tester.widget<TextField>(find.byKey(const Key('note-body')));
      expect(field.controller!.text, '');
      expect(field.focusNode!.hasFocus, isTrue);
      expect(field.controller!.selection.isValid, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('editor: akhir nomor dan kutipan tetap menerima ketikan', (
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

      NoteTextController fieldController(String key) =>
          tester
                  .widget<EditableText>(
                    find.descendant(
                      of: find.byKey(Key(key)),
                      matching: find.byType(EditableText),
                    ),
                  )
                  .controller
              as NoteTextController;
      void pressEnterOn(String key) {
        final field = fieldController(key);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: '${field.text}\n',
            selection: TextSelection.collapsed(
              offset: field.text.length + 1,
            ),
          ),
        );
      }

      void typeOn(String key, String value) {
        final field = fieldController(key);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: '${field.text}$value',
            selection: TextSelection.collapsed(
              offset: field.text.length + value.length,
            ),
          ),
        );
      }

      await tester.tap(find.byIcon(Icons.format_list_numbered));
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu');

      // Akhiri daftar bernomor: penanda baris terakhir dilepas, tetapi kolom
      // isiannya harus tetap kolom yang sama supaya kursor dan keyboard
      // tidak terlepas.
      pressEnterOn('note-body');
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu\n2. ');
      pressEnterOn('note-body-1');
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu\n');
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('note-body-1')))
            .focusNode
            ?.hasFocus,
        isTrue,
      );
      typeOn('note-body-1', 'dua');
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu\ndua');

      // Baris itu lalu dijadikan kutipan: barisnya pindah ke dalam blok
      // kutipan tanpa membuat ulang kolom isian.
      await tester.ensureVisible(find.byIcon(Icons.format_quote));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.format_quote));
      await tester.pumpAndSettle();
      expect(controller.quoteLines, [false, true]);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      // Enter pada baris kutipan kosong mengakhiri kutipan; kursor kembali
      // ke kolom yang sama dan ketikan berikutnya tetap masuk.
      pressEnterOn('note-body-1');
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu\ndua\n');
      pressEnterOn('note-body-2');
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu\ndua\n');
      expect(controller.quoteLines, [false, true, false]);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      typeOn('note-body-2', 'tiga');
      await tester.pumpAndSettle();
      expect(controller.text, '1. satu\ndua\ntiga');
      expect(tester.takeException(), isNull);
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

      await tester.tap(find.text('Simpan gambar'));
      await tester.pumpAndSettle();

      // Gagal membuat PNG akan memunculkan pesan khusus; penyimpanan ke
      // perangkat di host test memang tidak tersedia.
      expect(find.text('Gambar ayat gagal dibuat.'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
