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
