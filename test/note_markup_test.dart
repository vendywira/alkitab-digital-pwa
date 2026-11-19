import 'package:alkitab_pwa/shared/note_markup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('penanda format jadi span berformat', () {
    final spans = noteSpans('**tebal** dan _miring_', const TextStyle());
    final bold = spans.whereType<TextSpan>().where(
          (s) => s.text == 'tebal' && s.style?.fontWeight == FontWeight.bold,
        );
    final italic = spans.whereType<TextSpan>().where(
          (s) => s.text == 'miring' && s.style?.fontStyle == FontStyle.italic,
        );
    expect(bold, isNotEmpty);
    expect(italic, isNotEmpty);
  });

  test('garis bawah dan butir', () {
    final spans = noteSpans('__garis__\n• satu', const TextStyle());
    expect(
      spans.whereType<TextSpan>().any(
            (s) => s.style?.decoration == TextDecoration.underline,
          ),
      isTrue,
    );
    expect(spans.whereType<TextSpan>().any((s) => s.text == '• '), isTrue);
  });

  test('stripNoteMarkup membuang penanda', () {
    expect(stripNoteMarkup('**a** _b_ __c__'), 'a b c');
  });
}
