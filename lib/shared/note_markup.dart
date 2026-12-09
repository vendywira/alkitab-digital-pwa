import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Format catatan disimpan di DB sebagai penanda `**tebal**`, `_miring_`,
/// `__garis bawah__`, ditambah tag ukuran `<size=18>`, warna
/// `<color=#C62828>`, jenis huruf `<font=serif>` / `<font=mono>`, dan
/// perataan `<align=center>`. Baris kutipan memakai awalan `> `. Saat diedit
/// penanda dibuang: pengguna hanya melihat teks berformat, bukan kodenya.
const _bold = 1;
const _italic = 2;
const _underline = 4;

const _bits = [_bold, _italic, _underline];

/// Ukuran font yang boleh dipakai catatan.
const noteFontSizes = [12.0, 14.0, 16.0, 18.0, 22.0, 26.0];

/// Jenis huruf catatan: `null` = bawaan (Inter), `serif`, atau `mono`.
const noteFontFamilies = ['serif', 'mono'];

/// Satu tingkat menjorok daftar butir/bernomor (dua spasi).
const noteListIndent = '  ';

/// Level terdalam yang didukung daftar catatan.
const maxNoteListLevel = 4;

const noteBulletMarker = '•';

/// Satu baris daftar: penanda `• ` atau `1. ` (boleh menjorok per level).
class NoteListLine {
  const NoteListLine({
    required this.level,
    required this.ordered,
    required this.number,
    required this.content,
    required this.prefix,
  });

  /// Level 0 = tanpa menjorok.
  final int level;

  /// Bernomor (`1. `) atau butir (`• `).
  final bool ordered;

  /// Nomor pada penanda; 1 untuk butir.
  final int number;

  /// Isi baris tanpa penanda dan tanpa menjorok.
  final String content;

  /// Awalan baris apa adanya: menjorok + penanda + spasi.
  final String prefix;
}

final _listLinePattern = RegExp(r'^( *)(• |(\d+)\. )(.*)$');

/// Baca satu baris sebagai butir/bernomor, atau `null` bila bukan daftar.
NoteListLine? parseNoteListLine(String line) {
  final match = _listLinePattern.firstMatch(line);
  if (match == null) return null;
  final content = match.group(4)!;
  final prefix = line.substring(0, line.length - content.length);
  return NoteListLine(
    level: (match.group(1)!.length ~/ noteListIndent.length).clamp(
      0,
      maxNoteListLevel,
    ),
    ordered: match.group(3) != null,
    number: match.group(3) == null ? 1 : int.parse(match.group(3)!),
    content: content,
    prefix: prefix,
  );
}

/// Awalan daftar untuk level, jenis, dan nomor tertentu.
String noteListPrefix(int level, {required bool ordered, int number = 1}) {
  final indent = noteListIndent * level.clamp(0, maxNoteListLevel);
  return ordered ? '$indent$number. ' : '$indent$noteBulletMarker ';
}

/// Apakah teks berisi minimal satu baris daftar.
bool hasNoteListLine(String text) =>
    text.split('\n').any((line) => parseNoteListLine(line) != null);

String _markerFor(int bit) => switch (bit) {
  _bold => '**',
  _italic => '_',
  _ => '__',
};

/// Satu rentang teks berformat pada teks polos (tanpa penanda).
class NoteFormat {
  const NoteFormat(
    this.start,
    this.end,
    this.mask, {
    this.fontSize,
    this.color,
    this.fontFamily,
    this.textAlign,
  });

  final int start;
  final int end;
  final int mask;
  final double? fontSize;
  final Color? color;

  /// `null`, `serif`, atau `mono`.
  final String? fontFamily;

  /// `null` (kiri), `center`, atau `right`.
  final String? textAlign;

  bool get bold => mask & _bold != 0;
  bool get italic => mask & _italic != 0;
  bool get underline => mask & _underline != 0;
}

/// Gaya satu karakter saat parsing/serialisasi.
class _Style {
  const _Style({this.mask = 0, this.size, this.color, this.family, this.align});

  final int mask;
  final double? size;
  final Color? color;
  final String? family;
  final String? align;

  _Style withMask(int value) => _Style(
    mask: value,
    size: size,
    color: color,
    family: family,
    align: align,
  );
  _Style withSize(double? value) => _Style(
    mask: mask,
    size: value,
    color: color,
    family: family,
    align: align,
  );
  _Style withColor(Color? value) => _Style(
    mask: mask,
    size: size,
    color: value,
    family: family,
    align: align,
  );
  _Style withFamily(String? value) =>
      _Style(mask: mask, size: size, color: color, family: value, align: align);
  _Style withAlign(String? value) => _Style(
    mask: mask,
    size: size,
    color: color,
    family: family,
    align: value,
  );

  _Style merge(NoteFormat f) => _Style(
    mask: mask | f.mask,
    size: f.fontSize ?? size,
    color: f.color ?? color,
    family: f.fontFamily ?? family,
    align: f.textAlign ?? align,
  );

  @override
  bool operator ==(Object other) =>
      other is _Style &&
      other.mask == mask &&
      other.size == size &&
      other.color == color &&
      other.family == family &&
      other.align == align;

  @override
  int get hashCode => Object.hash(mask, size, color, family, align);
}

// `matchAsPrefix` sudah mengunci posisi; jangan pakai `^` karena hanya
// cocok di awal seluruh string.
final _sizeTag = RegExp(r'<size=(\d+(?:\.\d+)?)>');
final _colorTag = RegExp(r'<color=(#[0-9A-Fa-f]{6})>');
final _familyTag = RegExp(r'<font=(serif|sans|mono)>');
final _alignTag = RegExp(r'<align=(left|center|right|justify)>');

Color? _parseColor(String hex) {
  final value = int.tryParse(hex.substring(1), radix: 16);
  return value == null ? null : Color(0xFF000000 | value);
}

String _hexOf(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

String _sizeOf(double size) =>
    size == size.roundToDouble() ? '${size.toInt()}' : '$size';

/// Pisahkan teks tersimpan menjadi teks polos + daftar format.
({String text, List<NoteFormat> formats}) parseNoteBody(String raw) {
  final chars = StringBuffer();
  final styles = <_Style>[];
  var style = const _Style();
  var i = 0;

  while (i < raw.length) {
    if (raw.startsWith('**', i)) {
      style = style.withMask(style.mask ^ _bold);
      i += 2;
    } else if (raw.startsWith('__', i)) {
      style = style.withMask(style.mask ^ _underline);
      i += 2;
    } else if (raw.startsWith('<u>', i)) {
      style = style.withMask(style.mask ^ _underline);
      i += 3;
    } else if (raw.startsWith('</u>', i)) {
      style = style.withMask(style.mask ^ _underline);
      i += 4;
    } else if (raw[i] == '_') {
      style = style.withMask(style.mask ^ _italic);
      i += 1;
    } else if (_matchTag(raw, i, _sizeTag) case final m?) {
      style = style.withSize(double.parse(m.group(1)!));
      i = m.end;
    } else if (_matchTag(raw, i, _colorTag) case final m?) {
      style = style.withColor(_parseColor(m.group(1)!));
      i = m.end;
    } else if (_matchTag(raw, i, _familyTag) case final m?) {
      final family = m.group(1)!;
      style = style.withFamily(family == 'sans' ? null : family);
      i = m.end;
    } else if (_matchTag(raw, i, _alignTag) case final m?) {
      final align = m.group(1)!;
      style = style.withAlign(align == 'left' ? null : align);
      i = m.end;
    } else if (raw.startsWith('</size>', i)) {
      style = style.withSize(null);
      i += 7;
    } else if (raw.startsWith('</color>', i)) {
      style = style.withColor(null);
      i += 8;
    } else if (raw.startsWith('</font>', i)) {
      style = style.withFamily(null);
      i += 7;
    } else if (raw.startsWith('</align>', i)) {
      style = style.withAlign(null);
      i += 8;
    } else {
      chars.write(raw[i]);
      styles.add(style);
      i += 1;
    }
  }
  return (text: chars.toString(), formats: _runs(styles));
}

Match? _matchTag(String raw, int index, RegExp tag) =>
    tag.matchAsPrefix(raw, index);

/// Balikkan teks polos + format menjadi teks bertanda untuk disimpan.
String serializeNote(String text, List<NoteFormat> formats) {
  final styles = _styles(text.length, formats);
  final out = StringBuffer();
  var current = const _Style();
  for (var i = 0; i < text.length; i++) {
    final next = styles[i];
    if (next != current) {
      // Tutup dulu yang berubah, lalu buka yang baru.
      if (current.mask != next.mask) {
        for (final bit in _bits.reversed) {
          if (current.mask & bit != 0 && next.mask & bit == 0) {
            out.write(_markerFor(bit));
          }
        }
      }
      if (current.align != null && current.align != next.align) {
        out.write('</align>');
      }
      if (current.family != null && current.family != next.family) {
        out.write('</font>');
      }
      if (current.color != null && current.color != next.color) {
        out.write('</color>');
      }
      if (current.size != null && current.size != next.size) {
        out.write('</size>');
      }
      if (next.size != null && next.size != current.size) {
        out.write('<size=${_sizeOf(next.size!)}>');
      }
      if (next.color != null && next.color != current.color) {
        out.write('<color=${_hexOf(next.color!)}>');
      }
      if (next.family != null && next.family != current.family) {
        out.write('<font=${next.family}>');
      }
      if (next.align != null && next.align != current.align) {
        out.write('<align=${next.align}>');
      }
      if (next.mask != current.mask) {
        for (final bit in _bits) {
          if (next.mask & bit != 0 && current.mask & bit == 0) {
            out.write(_markerFor(bit));
          }
        }
      }
      current = next;
    }
    out.write(text[i]);
  }
  if (current.mask != 0) {
    for (final bit in _bits.reversed) {
      if (current.mask & bit != 0) out.write(_markerFor(bit));
    }
  }
  if (current.align != null) out.write('</align>');
  if (current.family != null) out.write('</font>');
  if (current.color != null) out.write('</color>');
  if (current.size != null) out.write('</size>');
  return out.toString();
}

typedef _QuoteExtract = ({
  String text,
  List<bool> quoted,
  List<int> prefixStarts,
});

/// Pisahkan penanda kutipan `> ` per baris dari teks yang terlihat.
_QuoteExtract _extractQuotes(String raw) {
  final buffer = StringBuffer();
  final quoted = <bool>[];
  final prefixStarts = <int>[];
  var lineStart = 0;
  while (true) {
    final newline = raw.indexOf('\n', lineStart);
    final lineEnd = newline == -1 ? raw.length : newline;
    final line = raw.substring(lineStart, lineEnd);
    final isQuote = line.startsWith('> ');
    quoted.add(isQuote);
    if (isQuote) {
      prefixStarts.add(buffer.length);
      buffer.write(line.substring(2));
    } else {
      buffer.write(line);
    }
    if (newline == -1) break;
    buffer.write('\n');
    lineStart = newline + 1;
  }
  return (text: buffer.toString(), quoted: quoted, prefixStarts: prefixStarts);
}

/// Geser rentang format setelah teks berubah karena ketikan pengguna.
///
/// Sisipan di tengah format memperluas format; sisipan tepat di batas tidak
/// ikut berformat, sama seperti editor teks biasa. Penggantian/penghapusan
/// memetakan batas format ke teks yang tersisa.
List<NoteFormat> _shiftFormatsForEdit(
  List<NoteFormat> formats,
  String oldText,
  String newText,
) {
  var prefix = 0;
  final maxPrefix = math.min(oldText.length, newText.length);
  while (prefix < maxPrefix &&
      oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
    prefix++;
  }
  var suffix = 0;
  final maxSuffix = math.min(
    oldText.length - prefix,
    newText.length - prefix,
  );
  while (suffix < maxSuffix &&
      oldText.codeUnitAt(oldText.length - 1 - suffix) ==
          newText.codeUnitAt(newText.length - 1 - suffix)) {
    suffix++;
  }
  final oldEnd = oldText.length - suffix;
  final delta = newText.length - oldText.length;
  final inserted = newText.length - prefix - suffix;
  final pureInsertion =
      inserted > 0 &&
      newText.replaceRange(prefix, prefix + inserted, '') == oldText;

  int mapStart(int pos) {
    if (pureInsertion) return pos < prefix ? pos : pos + inserted;
    if (pos <= prefix) return pos;
    if (pos >= oldEnd) return pos + delta;
    return prefix;
  }

  int mapEnd(int pos) {
    if (pureInsertion) return pos <= prefix ? pos : pos + inserted;
    if (pos <= prefix) return pos;
    if (pos >= oldEnd) return pos + delta;
    return prefix + inserted;
  }

  return [
    for (final f in formats)
      if (mapEnd(f.end) > mapStart(f.start))
        NoteFormat(
          mapStart(f.start).clamp(0, newText.length),
          mapEnd(f.end).clamp(0, newText.length),
          f.mask,
          fontSize: f.fontSize,
          color: f.color,
          fontFamily: f.fontFamily,
          textAlign: f.textAlign,
        ),
  ];
}

/// Geser rentang format setelah penanda kutipan dibuang dari tampilan.
List<NoteFormat> _shiftFormats(
  List<NoteFormat> formats,
  List<int> prefixStarts,
) {
  if (prefixStarts.isEmpty) return formats;
  int shift(int offset, {required bool end}) {
    var removed = 0;
    for (final start in prefixStarts) {
      if (offset >= start + 2) {
        removed += 2;
      } else if (offset > start) {
        removed += end ? 2 : offset - start;
      }
    }
    return offset - removed;
  }

  return [
    for (final f in formats)
      NoteFormat(
        shift(f.start, end: false),
        math.max(shift(f.start, end: false), shift(f.end, end: true)),
        f.mask,
        fontSize: f.fontSize,
        color: f.color,
        fontFamily: f.fontFamily,
        textAlign: f.textAlign,
      ),
  ];
}

/// Pisahkan isi tersimpan untuk pratinjau: teks terlihat, format, dan status
/// kutipan per baris (penanda `> ` dibuang).
({String text, List<NoteFormat> formats, List<bool> quoteLines})
parseNotePreview(String raw) {
  final parsed = parseNoteBody(raw);
  final quotes = _extractQuotes(parsed.text);
  return (
    text: quotes.text,
    formats: _shiftFormats(parsed.formats, quotes.prefixStarts),
    quoteLines: quotes.quoted,
  );
}

/// Teks catatan tanpa penanda format, untuk kartu & hasil cari.
String stripNoteMarkup(String raw) => parseNoteBody(raw).text
    .split('\n')
    .map((line) => line.startsWith('> ') ? line.substring(2) : line)
    .join('\n');

List<_Style> _styles(int length, List<NoteFormat> formats) {
  final styles = List<_Style>.filled(length, const _Style());
  for (final f in formats) {
    for (var i = math.max(0, f.start); i < math.min(length, f.end); i++) {
      styles[i] = styles[i].merge(f);
    }
  }
  return styles;
}

List<NoteFormat> _runs(List<_Style> styles) {
  final runs = <NoteFormat>[];
  if (styles.isEmpty) return runs;
  var start = 0;
  for (var i = 1; i <= styles.length; i++) {
    if (i == styles.length || styles[i] != styles[start]) {
      if (styles[start] != const _Style()) {
        runs.add(
          NoteFormat(
            start,
            i,
            styles[start].mask,
            fontSize: styles[start].size,
            color: styles[start].color,
            fontFamily: styles[start].family,
            textAlign: styles[start].align,
          ),
        );
      }
      start = i;
    }
  }
  return runs;
}

/// Gaya teks kutipan: miring dengan warna dasar yang sedikit dilembutkan.
///
/// Dipakai kolom isian (biasa maupun per baris daftar) dan tampilan baca
/// supaya kutipan tampil dengan warna dan gaya yang sama di kedua mode.
TextStyle noteQuoteStyle(TextStyle base) => base.copyWith(
  fontStyle: FontStyle.italic,
  color: base.color?.withValues(alpha: 0.72) ?? base.color,
);

TextStyle _styleOf(TextStyle base, NoteFormat f) {
  final family = switch (f.fontFamily) {
    'serif' => 'serif',
    'mono' => 'monospace',
    _ => null,
  };
  return base.copyWith(
    fontWeight: f.bold ? FontWeight.bold : base.fontWeight,
    fontStyle: f.italic ? FontStyle.italic : base.fontStyle,
    decoration: f.underline ? TextDecoration.underline : base.decoration,
    fontSize: f.fontSize ?? base.fontSize,
    color: f.color ?? base.color,
    fontFamily: family ?? base.fontFamily,
  );
}

/// Perataan baris pada posisi [offset]: `null` (kiri), `center`, `right`.
String? noteAlignmentAt(List<NoteFormat> formats, int offset) {
  for (final f in formats) {
    if (f.start <= offset && offset < f.end) return f.textAlign;
  }
  return null;
}

/// Span berformat untuk potongan teks [start]..[end].
///
/// Dipakai kolom isian maupun tampilan baca (termasuk per baris kutipan,
/// yang karenanya perlu dirender sendiri dengan offset berbeda).
TextSpan noteTextSpan({
  required String text,
  required List<NoteFormat> formats,
  required TextStyle base,
  int start = 0,
  int? end,
}) {
  final limit = (end ?? text.length).clamp(0, text.length);
  final from = start.clamp(0, limit);
  final spans = <TextSpan>[];
  var cursor = from;
  for (final f in formats) {
    final s = f.start.clamp(from, limit);
    final e = f.end.clamp(s, limit);
    if (e <= s) continue;
    if (s > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, s), style: base));
    }
    spans.add(TextSpan(text: text.substring(s, e), style: _styleOf(base, f)));
    cursor = e;
  }
  if (cursor < limit) {
    spans.add(TextSpan(text: text.substring(cursor, limit), style: base));
  }
  return TextSpan(style: base, children: spans);
}

/// Controller yang menampilkan format tanpa memperlihatkan penandanya.
///
/// ponytail: format hanya digeser saat tombol toolbar dipakai. Mengetik di
/// tengah teks berformat tidak menggeser rentang; cukup untuk catatan pendek.
class NoteTextController extends TextEditingController {
  NoteTextController({super.text});

  List<NoteFormat> formats = const [];

  /// Baris mana saja yang merupakan kutipan. Disimpan terpisah supaya
  /// penanda `> ` tidak ikut terlihat dan bisa diedit sebagai blok.
  List<bool> quoteLines = [];

  /// Muat teks tersimpan: penanda diubah jadi format.
  void load(String raw) {
    final parsed = parseNotePreview(raw);
    text = parsed.text;
    formats = parsed.formats;
    quoteLines = parsed.quoteLines;
  }

  /// Jaga rentang format tetap menempel pada teksnya saat pengguna mengetik,
  /// menghapus, atau menempel di tengah catatan.
  @override
  set value(TextEditingValue newValue) {
    final oldText = text;
    if (oldText != newValue.text && formats.isNotEmpty) {
      formats = _shiftFormatsForEdit(formats, oldText, newValue.text);
    }
    super.value = newValue;
  }

  /// Teks siap simpan (penanda dikembalikan).
  String serialize() {
    final raw = serializeNote(text, formats);
    if (!quoteLines.any((q) => q)) return raw;
    final lines = raw.split('\n');
    return [
      for (var i = 0; i < lines.length; i++)
        i < quoteLines.length && quoteLines[i] ? '> ${lines[i]}' : lines[i],
    ].join('\n');
  }

  void toggleBold() => _toggle(_bold);
  void toggleItalic() => _toggle(_italic);
  void toggleUnderline() => _toggle(_underline);

  /// Terapkan ukuran font (null = bawaan) pada pilihan, atau seluruh catatan.
  void setFontSize(double? size) =>
      _mapSelected((style) => style.withSize(size));

  /// Terapkan warna teks (null = bawaan).
  void setColor(Color? color) =>
      _mapSelected((style) => style.withColor(color));

  /// Terapkan jenis huruf: null (bawaan), `serif`, atau `mono`.
  void setFontFamily(String? family) =>
      _mapSelected((style) => style.withFamily(family));

  /// Terapkan perataan catatan: null/`left`, `center`, `right`, atau
  /// `justify`. Perataan berlaku untuk seluruh catatan.
  void setTextAlign(String? align) {
    if (text.isEmpty) return;
    final styles = _styles(text.length, formats);
    final value = align == 'left' ? null : align;
    for (var i = 0; i < styles.length; i++) {
      styles[i] = styles[i].withAlign(value);
    }
    formats = _runs(styles);
    notifyListeners();
  }

  /// Format yang berlaku di awal pilihan (atau awal catatan). Dipakai panel
  /// format untuk menandai pilihan yang sedang aktif.
  NoteFormat? formatAtSelection() {
    if (text.isEmpty) return null;
    final range = _selectionRange();
    final styles = _styles(text.length, formats);
    final style = styles[range.$1.clamp(0, text.length - 1)];
    if (style == const _Style()) return null;
    return NoteFormat(
      range.$1,
      range.$2,
      style.mask,
      fontSize: style.size,
      color: style.color,
      fontFamily: style.family,
      textAlign: style.align,
    );
  }

  void _toggle(int bit) {
    final range = _selectionRange();
    final styles = _styles(text.length, formats);
    final on = !styles
        .sublist(range.$1, range.$2)
        .every((s) => s.mask & bit != 0);
    for (var i = range.$1; i < range.$2; i++) {
      final style = styles[i];
      styles[i] = style.withMask(on ? style.mask | bit : style.mask & ~bit);
    }
    formats = _runs(styles);
    notifyListeners();
  }

  void _mapSelected(_Style Function(_Style) change) {
    if (text.isEmpty) return;
    final range = _selectionRange();
    final styles = _styles(text.length, formats);
    for (var i = range.$1; i < range.$2; i++) {
      styles[i] = change(styles[i]);
    }
    formats = _runs(styles);
    notifyListeners();
  }

  /// Rentang yang dikenai tombol format: pilihan, atau seluruh teks.
  (int, int) _selectionRange() {
    final sel = selection;
    var start = sel.isValid ? sel.start : 0;
    var end = sel.isValid ? sel.end : 0;
    if (end < start) (start, end) = (end, start);
    if (end <= start) {
      start = 0;
      end = text.length;
    }
    return (start, end);
  }

  /// Sisipkan teks literal di kursor (butir `• `, tanda kutip, penomoran).
  void insertText(String value, {bool atLineStart = false}) {
    final sel = selection;
    var offset = sel.isValid ? sel.start : text.length;
    if (atLineStart) {
      final lineStart = offset == 0 ? -1 : text.lastIndexOf('\n', offset - 1);
      offset = lineStart == -1 ? 0 : lineStart + 1;
    }
    final styles = _styles(text.length, formats);
    final carried = offset > 0 && styles.isNotEmpty
        ? styles[offset - 1]
        : const _Style();
    final next = [...styles]
      ..insertAll(offset, List<_Style>.filled(value.length, carried));
    text = text.replaceRange(offset, offset, value);
    formats = _runs(next);
    selection = TextSelection.collapsed(offset: offset + value.length);
  }

  /// Butir daftar pada baris kursor (menekan lagi membuang butirnya).
  void insertBullet() => applyList(ordered: false);

  /// Daftar bernomor pada baris kursor (menekan lagi membuang nomornya).
  void insertNumbered() => applyList(ordered: true);

  /// Terapkan atau batalkan penanda daftar pada baris kursor.
  ///
  /// Level mengikuti baris itu sendiri, jadi mengubah butir menjadi nomor
  /// (atau sebaliknya) tidak menghilangkan tingkat menjoroknya. Nomor selalu
  /// dirapikan ulang lewat [renumberNumberedLists].
  void applyList({required bool ordered}) {
    final sel = selection;
    if (!sel.isValid) return;
    final (start, end) = _lineBoundsAt(sel.start);
    final info = parseNoteListLine(text.substring(start, end));
    if (info != null && info.ordered == ordered) {
      _replaceRange(start, start + info.prefix.length, '');
    } else {
      final level = info?.level ?? 0;
      final prefix = noteListPrefix(level, ordered: ordered);
      if (info != null) {
        _replaceRange(start, start + info.prefix.length, prefix);
      } else {
        _replaceRange(start, start, prefix);
      }
    }
    renumberNumberedLists();
  }

  /// Majukan (Tab) atau mundurkan (Shift+Tab) level baris daftar kursor.
  void indentList({required bool increase}) {
    final sel = selection;
    if (!sel.isValid) return;
    final (start, end) = _lineBoundsAt(sel.start);
    final info = parseNoteListLine(text.substring(start, end));
    if (info == null) return;
    final level = increase ? info.level + 1 : info.level - 1;
    if (level < 0 || level > maxNoteListLevel || level == info.level) return;
    _replaceRange(
      start,
      start + info.prefix.length,
      noteListPrefix(level, ordered: info.ordered, number: info.number),
    );
    renumberNumberedLists();
  }

  /// Batas baris (tanpa `\n`) yang memuat [offset].
  (int, int) _lineBoundsAt(int offset) {
    final safe = offset.clamp(0, text.length);
    final start = safe == 0 ? 0 : text.lastIndexOf('\n', safe - 1) + 1;
    final newline = text.indexOf('\n', safe);
    return (start, newline == -1 ? text.length : newline);
  }

  /// Ganti rentang teks sambil menjaga format di sekitarnya dan kursor.
  void _replaceRange(int start, int end, String value) {
    final styles = [..._styles(text.length, formats)];
    final carried = end < styles.length
        ? styles[end]
        : start > 0 && styles.isNotEmpty
        ? styles[start - 1]
        : const _Style();
    final next = [...styles]
      ..replaceRange(
        start.clamp(0, styles.length),
        end.clamp(start, styles.length),
        List<_Style>.filled(value.length, carried),
      );
    var caret = selection.isValid ? selection.baseOffset : null;
    text = text.replaceRange(start, end, value);
    formats = _runs(next);
    if (caret != null) {
      final delta = value.length - (end - start);
      if (caret >= end) {
        caret += delta;
      } else if (caret > start) {
        caret = start + value.length;
      }
      selection = TextSelection.collapsed(offset: caret.clamp(0, text.length));
    }
    notifyListeners();
  }

  /// Ubah baris terpilih menjadi kutipan blok atau sebaliknya.
  ///
  /// Kutipan bisa terdiri dari banyak baris sekaligus dan tidak mengubah
  /// teks yang terlihat, sehingga pengguna bebas memecah atau menghapusnya.
  void toggleQuote() {
    if (text.isEmpty) return;
    _ensureQuoteLines();
    final sel = selection;
    var start = sel.isValid ? sel.start : 0;
    var end = sel.isValid ? sel.end : text.length;
    if (end < start) (start, end) = (end, start);

    final firstLine = '\n'.allMatches(text.substring(0, start)).length;
    final lastLine = '\n'
        .allMatches(text.substring(0, end))
        .length
        .clamp(firstLine, quoteLines.length - 1);
    final allQuoted = [
      for (var i = firstLine; i <= lastLine; i++) quoteLines[i],
    ].every((q) => q);
    for (var i = firstLine; i <= lastLine; i++) {
      quoteLines[i] = !allQuoted;
    }
    notifyListeners();
  }

  bool get hasQuotes => quoteLines.any((q) => q);

  /// Sesuaikan jumlah status kutipan setelah teks berubah (Enter, hapus,
  /// tempel). Baris baru hasil Enter mewarisi kutipan baris sebelumnya.
  void syncQuoteLines(String previous) {
    final oldLines = previous.split('\n');
    final newLines = text.split('\n');
    if (quoteLines.length < oldLines.length) {
      quoteLines.addAll(
        List<bool>.filled(oldLines.length - quoteLines.length, false),
      );
    } else if (quoteLines.length > oldLines.length) {
      quoteLines = quoteLines.take(oldLines.length).toList();
    }
    if (oldLines.length == newLines.length) return;

    var prefix = 0;
    while (prefix < oldLines.length &&
        prefix < newLines.length &&
        oldLines[prefix] == newLines[prefix]) {
      prefix++;
    }
    var oldEnd = oldLines.length - 1;
    var newEnd = newLines.length - 1;
    while (oldEnd >= prefix &&
        newEnd >= prefix &&
        oldLines[oldEnd] == newLines[newEnd]) {
      oldEnd--;
      newEnd--;
    }
    final removed = oldEnd - prefix + 1;
    final added = newEnd - prefix + 1;
    final inserted = <bool>[];
    if (removed == 0 && added == 1 && prefix > 0) {
      final previousQuoted =
          prefix - 1 < quoteLines.length && quoteLines[prefix - 1];
      inserted.add(previousQuoted && newLines[prefix - 1].trim().isNotEmpty);
    } else {
      inserted.addAll(List<bool>.filled(math.max(0, added), false));
    }
    quoteLines = [
      ...quoteLines.take(prefix),
      ...inserted,
      ...quoteLines.skip(prefix + math.max(0, removed)),
    ];
  }

  /// Enter di baris kutipan kosong mengakhiri kutipan (break); Enter pada
  /// baris kutipan berisi melanjutkan kutipan ke baris baru.
  void continueQuoteLine() {
    final sel = selection;
    if (!sel.isValid || !sel.isCollapsed) return;
    final caret = sel.baseOffset;
    if (caret == 0 || caret > text.length || text[caret - 1] != '\n') return;
    final current = '\n'.allMatches(text.substring(0, caret)).length;
    final previous = current - 1;
    if (previous < 0 || previous >= quoteLines.length) return;
    if (!quoteLines[previous]) return;
    final lineStart = previous == 0 ? 0 : text.lastIndexOf('\n', caret - 2) + 1;
    final previousText = text.substring(lineStart, caret - 1);
    if (previousText.trim().isEmpty && caret == text.length) {
      // Enter pada baris kutipan kosong: buang baris kosong hasil Enter juga,
      // sama seperti daftar yang berakhir di baris itu.
      quoteLines[previous] = false;
      if (current < quoteLines.length) quoteLines.removeAt(current);
      _replaceRange(caret - 1, caret, '');
      return;
    }
    if (previousText.trim().isEmpty) {
      quoteLines[previous] = false;
      if (current < quoteLines.length) quoteLines[current] = false;
    } else if (current < quoteLines.length && !quoteLines[current]) {
      quoteLines[current] = true;
    }
    notifyListeners();
  }

  void _ensureQuoteLines() {
    final count = text.split('\n').length;
    if (quoteLines.length == count) return;
    if (quoteLines.length < count) {
      quoteLines = [
        ...quoteLines,
        ...List<bool>.filled(count - quoteLines.length, false),
      ];
    } else {
      quoteLines = quoteLines.take(count).toList();
    }
  }

  /// Penomoran ulang baris daftar bernomor agar berurutan per level.
  ///
  /// Level yang lebih dalam mulai dari 1 lagi setiap kali induknya berganti,
  /// dan baris biasa / butir memutus urutan nomor.
  void renumberNumberedLists({
    List<int>? counters,
    List<bool>? lastOrdered,
  }) {
    final replacements = <({int start, int end, String value})>[];
    final counts = counters ?? <int>[];
    final ordered = lastOrdered ?? <bool>[];
    var offset = 0;
    for (final line in text.split('\n')) {
      final info = parseNoteListLine(line);
      if (info == null) {
        counts.clear();
        ordered.clear();
        offset += line.length + 1;
        continue;
      }
      final level = info.level;
      while (counts.length <= level) {
        counts.add(0);
        ordered.add(false);
      }
      for (var i = level + 1; i < counts.length; i++) {
        counts[i] = 0;
        ordered[i] = false;
      }
      if (info.ordered) {
        final continues = ordered[level] && counts[level] > 0;
        final number = continues ? counts[level] + 1 : 1;
        counts[level] = number;
        ordered[level] = true;
        final prefix = noteListPrefix(level, ordered: true, number: number);
        if (info.prefix != prefix) {
          replacements.add((
            start: offset,
            end: offset + info.prefix.length,
            value: prefix,
          ));
        }
      } else {
        counts[level] = 0;
        ordered[level] = false;
      }
      offset += line.length + 1;
    }
    if (replacements.isEmpty) return;

    final styles = [..._styles(text.length, formats)];
    var updated = text;
    final caret = selection.isValid ? selection.baseOffset : null;
    var newCaret = caret;
    for (final r in replacements.reversed) {
      final carried = r.end < styles.length ? styles[r.end] : const _Style();
      styles.replaceRange(
        r.start,
        math.min(r.end, styles.length),
        List<_Style>.filled(r.value.length, carried),
      );
      updated = updated.replaceRange(r.start, r.end, r.value);
      if (newCaret != null) {
        final delta = r.value.length - (r.end - r.start);
        if (newCaret >= r.end) {
          newCaret += delta;
        } else if (newCaret > r.start) {
          newCaret = r.start + r.value.length;
        }
      }
    }
    text = updated;
    formats = _runs(styles);
    if (newCaret != null) {
      selection = TextSelection.collapsed(
        offset: newCaret.clamp(0, updated.length),
      );
    }
    notifyListeners();
  }

  /// Setelah Enter di baris daftar, lanjutkan penandanya di baris baru.
  ///
  /// Butir berisi melanjutkan butir yang sama; nomor bertambah satu. Enter
  /// pada butir kosong justru mengakhiri daftar: penanda dan baris barunya
  /// dibuang sehingga baris itu menjadi baris biasa.
  void continueListLine() {
    final sel = selection;
    if (!sel.isValid || !sel.isCollapsed) return;
    final caret = sel.baseOffset;
    if (caret == 0 || caret > text.length || text[caret - 1] != '\n') return;
    final previousStart = caret == 1
        ? 0
        : text.lastIndexOf('\n', caret - 2) + 1;
    final previous = text.substring(previousStart, caret - 1);
    final info = parseNoteListLine(previous);
    if (info == null) return;
    if (info.content.trim().isEmpty) {
      // Enter pada butir kosong: buang penanda + baris baru, kursor kembali.
      _replaceRange(previousStart, caret, '');
      renumberNumberedLists();
      return;
    }
    final prefix = noteListPrefix(
      info.level,
      ordered: info.ordered,
      number: info.ordered ? info.number + 1 : 1,
    );
    insertText(prefix, atLineStart: true);
    renumberNumberedLists();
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
    if (!hasQuotes) {
      return noteTextSpan(text: text, formats: formats, base: base);
    }

    // Gaya kutipan di kolom isian: isi baris miring dengan warna lebih
    // lembut, tanpa menampilkan penanda `> ` sama sekali.
    _ensureQuoteLines();
    final quoted = noteQuoteStyle(base);
    final spans = <TextSpan>[];
    var lineStart = 0;
    var line = 0;
    while (true) {
      final newline = text.indexOf('\n', lineStart);
      final lineEnd = newline == -1 ? text.length : newline;
      final isQuote = line < quoteLines.length && quoteLines[line];
      spans.add(
        noteTextSpan(
          text: text,
          formats: formats,
          base: isQuote ? quoted : base,
          start: lineStart,
          end: lineEnd,
        ),
      );
      if (newline == -1) break;
      spans.add(TextSpan(text: '\n', style: base));
      lineStart = newline + 1;
      line++;
    }
    return TextSpan(style: base, children: spans);
  }
}
