import 'package:alkitab_pwa/shared/note_markup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('penanda lama jadi teks polos + format', () {
    final parsed = parseNoteBody('**tebal** dan _miring_ dan __garis__');
    expect(parsed.text, 'tebal dan miring dan garis');
    expect(parsed.formats.any((f) => f.bold), isTrue);
    expect(parsed.formats.any((f) => f.italic), isTrue);
    expect(parsed.formats.any((f) => f.underline), isTrue);
  });

  test('simpan lalu muat lagi tidak berubah', () {
    final raw = '**a** _b_ __c__';
    final parsed = parseNoteBody(raw);
    expect(serializeNote(parsed.text, parsed.formats), raw);
  });

  test('stripNoteMarkup membuang penanda', () {
    expect(stripNoteMarkup('**a** _b_ __c__'), 'a b c');
  });

  test('ukuran, warna, dan jenis huruf bertahan setelah simpan-muat', () {
    final raw =
        '<size=18><color=#C62828><font=serif>besar</font></color></size> '
        'biasa';
    final parsed = parseNoteBody(raw);
    expect(parsed.text, 'besar biasa');
    final big = parsed.formats.first;
    expect(big.fontSize, 18.0);
    expect(big.color, const Color(0xFFC62828));
    expect(big.fontFamily, 'serif');
    expect(serializeNote(parsed.text, parsed.formats), raw);
  });

  test('format atribut hanya berlaku pada teks terpilih', () {
    final controller = NoteTextController()..load('merah biasa');
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    controller.setColor(const Color(0xFF2E7D32));
    controller.setFontSize(18);
    controller.setFontFamily('mono');
    expect(
      controller.serialize(),
      '<size=18><color=#2E7D32><font=mono>merah</font></color></size> biasa',
    );

    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    controller.setColor(null);
    controller.setFontSize(null);
    controller.setFontFamily(null);
    expect(controller.serialize(), 'merah biasa');
  });

  test('daftar butir dan nomor disisipkan di awal baris', () {
    final controller = NoteTextController()..text = '1. satu\n';
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    controller.insertNumbered();
    expect(controller.text, '1. satu\n2. ');

    controller.insertBullet();
    expect(controller.text, '1. satu\n• 2. ');
  });

  test('kutipan tanpa penanda terlihat dan bisa dibatalkan', () {
    final controller = NoteTextController()..load('kutipan ini');
    controller.toggleQuote();
    expect(controller.text, 'kutipan ini');
    expect(controller.quoteLines, [true]);
    expect(controller.serialize(), '> kutipan ini');
    controller.toggleQuote();
    expect(controller.text, 'kutipan ini');
    expect(controller.quoteLines, [false]);
    expect(
      stripNoteMarkup('> baris pertama\n> baris kedua'),
      'baris pertama\nbaris kedua',
    );
  });

  test('perataan berlaku untuk seluruh catatan dan bertahan', () {
    final controller = NoteTextController()..load('baris satu\nbaris dua');
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
    controller.setTextAlign('center');
    final raw = controller.serialize();
    expect(raw, '<align=center>baris satu\nbaris dua</align>');
    final parsed = parseNoteBody(raw);
    expect(parsed.text, 'baris satu\nbaris dua');
    expect(noteAlignmentAt(parsed.formats, 0), 'center');
    expect(noteAlignmentAt(parsed.formats, 11), 'center');

    controller.setTextAlign('justify');
    expect(
      controller.serialize(),
      '<align=justify>baris satu\nbaris dua</align>',
    );

    controller.setTextAlign('left');
    expect(controller.serialize(), 'baris satu\nbaris dua');
  });

  test('nomor daftar dirapikan ulang per blok', () {
    final controller = NoteTextController()
      ..text = '1. satu\n5. dua\n3. tiga\nbukan daftar\n7. lagi';
    controller.renumberNumberedLists();
    expect(controller.text, '1. satu\n2. dua\n3. tiga\nbukan daftar\n1. lagi');
  });

  test('Enter di baris bernomor melanjutkan nomornya', () {
    final controller = NoteTextController()..text = '1. satu\n';
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    controller.continueNumberedLine();
    expect(controller.text, '1. satu\n2. ');

    // Enter pada butir kosong tidak menambah nomor.
    final empty = NoteTextController()..text = '1. satu\n2. \n';
    empty.selection = TextSelection.collapsed(offset: empty.text.length);
    empty.continueNumberedLine();
    expect(empty.text, '1. satu\n2. \n');
  });

  testWidgets('kolom isian menampilkan kutipan tanpa penanda', (tester) async {
    final controller = NoteTextController()..load('> kutipan\nbiasa\n> lagi');
    expect(controller.text, 'kutipan\nbiasa\nlagi');
    expect(controller.quoteLines, [true, false, true]);
    expect(controller.serialize(), '> kutipan\nbiasa\n> lagi');

    TextSpan? span;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            span = controller.buildTextSpan(
              context: context,
              style: const TextStyle(),
              withComposing: false,
            );
            return const SizedBox();
          },
        ),
      ),
    );
    final text = span!.toPlainText();
    expect(text, controller.text);
    expect(text.contains('> '), isFalse);
    final quoted = span!.children!.whereType<TextSpan>().firstWhere(
      (s) =>
          s.children?.any((c) => c.style?.fontStyle == FontStyle.italic) ??
          false,
    );
    expect((quoted.children!.first as TextSpan).text, 'kutipan');
  });

  test('kutipan multi baris bisa dilanjutkan dan diputus', () {
    final controller = NoteTextController()..load('> satu\n> dua');
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 8);
    controller.toggleQuote();
    expect(controller.quoteLines, [false, false]);

    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 8);
    controller.toggleQuote();
    expect(controller.quoteLines, [true, true]);

    // Enter di baris kutipan berisi melanjutkan kutipan.
    final typed = NoteTextController()..load('> satu');
    typed.text = 'satu\n';
    typed.selection = const TextSelection.collapsed(offset: 5);
    typed.syncQuoteLines('satu');
    typed.continueQuoteLine();
    expect(typed.quoteLines, [true, true]);

    // Enter di baris kutipan kosong mengakhiri kutipan.
    typed.text = 'satu\n\n';
    typed.selection = const TextSelection.collapsed(offset: 6);
    typed.syncQuoteLines('satu\n');
    typed.continueQuoteLine();
    expect(typed.quoteLines, [true, false, false]);
  });

  testWidgets('controller menampilkan format tanpa penanda', (tester) async {
    final controller = NoteTextController()..load('**tebal** biasa');
    expect(controller.text, 'tebal biasa');
    expect(controller.serialize(), '**tebal** biasa');

    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    controller.toggleItalic();
    expect(controller.serialize(), '**_tebal_** biasa');

    controller.toggleBold();
    expect(controller.serialize(), '_tebal_ biasa');

    TextSpan? span;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            span = controller.buildTextSpan(
              context: context,
              style: const TextStyle(),
              withComposing: false,
            );
            return const SizedBox();
          },
        ),
      ),
    );
    final styled = span!.children!.whereType<TextSpan>();
    expect(styled.any((s) => s.style?.fontStyle == FontStyle.italic), isTrue);
  });
}
