import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Format catatan disimpan di DB sebagai penanda `**tebal**`, `_miring_`,
/// `__garis bawah__`. Saat diedit penanda dibuang: pengguna hanya melihat
/// teks berformat, bukan kodenya.
const _bold = 1;
const _italic = 2;
const _underline = 4;

const _bits = [_bold, _italic, _underline];

String _markerFor(int bit) => switch (bit) {
  _bold => '**',
  _italic => '_',
  _ => '__',
};

/// Satu rentang teks berformat pada teks polos (tanpa penanda).
class NoteFormat {
  const NoteFormat(this.start, this.end, this.mask);

  final int start;
  final int end;
  final int mask;

  bool get bold => mask & _bold != 0;
  bool get italic => mask & _italic != 0;
  bool get underline => mask & _underline != 0;
}

/// Pisahkan teks tersimpan menjadi teks polos + daftar format.
({String text, List<NoteFormat> formats}) parseNoteBody(String raw) {
  final chars = StringBuffer();
  final masks = <int>[];
  var mask = 0;
  var i = 0;

  void toggle(int bit) => mask ^= bit;

  while (i < raw.length) {
    if (raw.startsWith('**', i)) {
      toggle(_bold);
      i += 2;
    } else if (raw.startsWith('__', i)) {
      toggle(_underline);
      i += 2;
    } else if (raw.startsWith('<u>', i)) {
      toggle(_underline);
      i += 3;
    } else if (raw.startsWith('</u>', i)) {
      toggle(_underline);
      i += 4;
    } else if (raw[i] == '_') {
      toggle(_italic);
      i += 1;
    } else {
      chars.write(raw[i]);
      masks.add(mask);
      i += 1;
    }
  }
  return (text: chars.toString(), formats: _runs(masks));
}

/// Balikkan teks polos + format menjadi teks bertanda untuk disimpan.
String serializeNote(String text, List<NoteFormat> formats) {
  final masks = _masks(text.length, formats);
  final out = StringBuffer();
  var current = 0;
  for (var i = 0; i < text.length; i++) {
    final next = masks[i];
    if (next != current) {
      for (final bit in _bits.reversed) {
        if (current & bit != 0 && next & bit == 0) out.write(_markerFor(bit));
      }
      for (final bit in _bits) {
        if (next & bit != 0 && current & bit == 0) out.write(_markerFor(bit));
      }
      current = next;
    }
    out.write(text[i]);
  }
  for (final bit in _bits.reversed) {
    if (current & bit != 0) out.write(_markerFor(bit));
  }
  return out.toString();
}

/// Teks catatan tanpa penanda format, untuk kartu & hasil cari.
String stripNoteMarkup(String raw) => parseNoteBody(raw).text;

List<int> _masks(int length, List<NoteFormat> formats) {
  final masks = List<int>.filled(length, 0);
  for (final f in formats) {
    for (var i = math.max(0, f.start); i < math.min(length, f.end); i++) {
      masks[i] |= f.mask;
    }
  }
  return masks;
}

List<NoteFormat> _runs(List<int> masks) {
  final runs = <NoteFormat>[];
  if (masks.isEmpty) return runs;
  var start = 0;
  for (var i = 1; i <= masks.length; i++) {
    if (i == masks.length || masks[i] != masks[start]) {
      if (masks[start] != 0) runs.add(NoteFormat(start, i, masks[start]));
      start = i;
    }
  }
  return runs;
}

TextStyle _styleOf(TextStyle base, int mask) => base.copyWith(
  fontWeight: mask & _bold != 0 ? FontWeight.bold : base.fontWeight,
  fontStyle: mask & _italic != 0 ? FontStyle.italic : base.fontStyle,
  decoration: mask & _underline != 0
      ? TextDecoration.underline
      : base.decoration,
);

/// Controller yang menampilkan format tanpa memperlihatkan penandanya.
///
/// ponytail: format hanya digeser saat tombol toolbar dipakai. Mengetik di
/// tengah teks berformat tidak menggeser rentang; cukup untuk catatan pendek.
class NoteTextController extends TextEditingController {
  NoteTextController({super.text});

  List<NoteFormat> formats = const [];

  /// Muat teks tersimpan: penanda diubah jadi format.
  void load(String raw) {
    final parsed = parseNoteBody(raw);
    formats = parsed.formats;
    text = parsed.text;
  }

  /// Teks siap simpan (penanda dikembalikan).
  String serialize() => serializeNote(text, formats);

  void toggleBold() => _toggle(_bold);
  void toggleItalic() => _toggle(_italic);
  void toggleUnderline() => _toggle(_underline);

  void _toggle(int bit) {
    final sel = selection;
    var start = sel.isValid ? sel.start : 0;
    var end = sel.isValid ? sel.end : 0;
    if (end <= start) {
      start = 0;
      end = text.length;
    }
    if (end <= start) return;
    final masks = _masks(text.length, formats);
    final on = !masks.sublist(start, end).every((m) => m & bit != 0);
    for (var i = start; i < end; i++) {
      masks[i] = on ? masks[i] | bit : masks[i] & ~bit;
    }
    formats = _runs(masks);
    notifyListeners();
  }

  /// Sisipkan teks literal di kursor (butir `• `, tanda kutip).
  void insertText(String value, {bool atLineStart = false}) {
    final sel = selection;
    var offset = sel.isValid ? sel.start : text.length;
    if (atLineStart) {
      final lineStart = offset == 0 ? -1 : text.lastIndexOf('\n', offset - 1);
      offset = lineStart == -1 ? 0 : lineStart + 1;
    }
    final masks = _masks(text.length, formats);
    final carried = offset > 0 && masks.isNotEmpty ? masks[offset - 1] : 0;
    final next = [...masks]
      ..insertAll(offset, List<int>.filled(value.length, carried));
    text = text.replaceRange(offset, offset, value);
    formats = _runs(next);
    selection = TextSelection.collapsed(offset: offset + value.length);
  }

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
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final f in formats) {
      final start = f.start.clamp(0, text.length);
      final end = f.end.clamp(start, text.length);
      if (start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, start), style: base));
      }
      if (end > start) {
        spans.add(
          TextSpan(
            text: text.substring(start, end),
            style: _styleOf(base, f.mask),
          ),
        );
      }
      cursor = end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: base));
    }
    return TextSpan(style: base, children: spans);
  }
}
