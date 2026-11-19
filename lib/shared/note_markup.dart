import 'package:flutter/material.dart';

import '../app/theme/tokens.dart';

/// Penanda format catatan: `**tebal**`, `_miring_`, `__garis bawah__`,
/// baris `• ` sebagai daftar butir.

/// Ubah teks catatan menjadi span berformat (dipakai TextField & pratinjau).
List<InlineSpan> noteSpans(String text, TextStyle base) {
  final lines = text.split('\n');
  final spans = <InlineSpan>[];
  for (var i = 0; i < lines.length; i++) {
    if (i > 0) spans.add(const TextSpan(text: '\n'));
    final line = lines[i];
    if (line.startsWith('• ')) {
      spans.add(
        TextSpan(
          text: '• ',
          style: base.copyWith(
            color: AppTokens.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      spans.addAll(_inline(line.substring(2), base));
    } else {
      spans.addAll(_inline(line, base));
    }
  }
  return spans;
}

List<InlineSpan> _inline(String text, TextStyle base) {
  final parts = text.split(RegExp(r'\*\*|__|_|<u>|</u>'));
  final marks = RegExp(r'\*\*|__|_|<u>|</u>')
      .allMatches(text)
      .map((m) => m.group(0)!)
      .toList();
  var bold = false;
  var italic = false;
  var underline = false;
  final spans = <InlineSpan>[];
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isNotEmpty) {
      spans.add(
        TextSpan(
          text: parts[i],
          style: base.copyWith(
            fontWeight: bold ? FontWeight.bold : base.fontWeight,
            fontStyle: italic ? FontStyle.italic : base.fontStyle,
            decoration: underline ? TextDecoration.underline : null,
          ),
        ),
      );
    }
    if (i >= marks.length) continue;
    switch (marks[i]) {
      case '**':
        bold = !bold;
      case '__' || '<u>' || '</u>':
        underline = !underline;
      case '_':
        italic = !italic;
    }
  }
  return spans;
}

/// Teks catatan tanpa penanda format, untuk kartu & hasil cari.
String stripNoteMarkup(String text) => text
    .replaceAll('**', '')
    .replaceAll('__', '')
    .replaceAll('<u>', '')
    .replaceAll('</u>', '')
    .replaceAll('_', '');

/// Controller yang merender format saat mengetik.
class NoteTextController extends TextEditingController {
  NoteTextController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (withComposing) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final base = style ?? const TextStyle();
    return TextSpan(style: base, children: noteSpans(text, base));
  }
}
