import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../note_markup.dart';

/// Perataan catatan dari nilai tersimpan (`center`, `right`, `justify`).
TextAlign noteTextAlignOf(String? align) => switch (align) {
  'center' => TextAlign.center,
  'right' => TextAlign.right,
  'justify' => TextAlign.justify,
  _ => TextAlign.left,
};

/// Layout satu baris catatan: menjorok level, parit penanda, lalu isi baris.
///
/// Dipakai mode edit, mode baca, dan pratinjau kartu supaya indentasi daftar
/// butir/bernomor selalu sama di semua tempat.
class NoteLineLayout extends StatelessWidget {
  const NoteLineLayout({
    required this.level,
    required this.marker,
    required this.style,
    required this.child,
    super.key,
  });

  /// Level 0 = tanpa menjorok.
  final int level;

  /// `1.` atau `•`; `null` untuk baris biasa tanpa penanda.
  final String? marker;
  final TextStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final marker = this.marker;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Baris biasa tidak menjorok sama sekali; hanya baris daftar yang
        // punya menjorok level + parit penanda + jarak ke teks.
        SizedBox(
          width: marker == null
              ? 0
              : level.clamp(0, maxNoteListLevel) * AppTokens.space16,
        ),
        SizedBox(
          width: marker == null ? 0 : AppTokens.space24,
          child: marker == null
              ? null
              : Text(
                  marker,
                  textAlign: TextAlign.right,
                  style: style.copyWith(color: AppTokens.textSoft),
                ),
        ),
        SizedBox(width: marker == null ? 0 : AppTokens.space8),
        // Isi baris selalu di posisi yang sama dalam pohon widget, jadi kolom
        // isian tidak dibuat ulang (dan fokus/kursor tidak lepas) ketika
        // penanda daftar muncul atau hilang.
        Expanded(child: child),
      ],
    );
  }
}

/// Blok kutipan: latar lembut, garis tepi kiri, dan padding yang sama untuk
/// mode edit, mode baca, dan pratinjau kartu.
class NoteQuoteBlock extends StatelessWidget {
  const NoteQuoteBlock({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(
        top: AppTokens.space2,
        bottom: AppTokens.space6,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTokens.primary.withValues(
          alpha: AppTokens.isDark(context) ? 0.16 : 0.06,
        ),
        borderRadius: BorderRadius.circular(AppTokens.radius6),
      ),
      // Stack dipakai agar garis tepi kiri setinggi blok tanpa perlu tinggi
      // terbatas seperti Row stretch di dalam daftar bergulir.
      child: Stack(
        children: [
          const Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 3,
            child: ColoredBox(color: AppTokens.primary),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space10,
              AppTokens.space6,
              AppTokens.space8,
              AppTokens.space4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris catatan siap tampil: teks berformat dengan parit penanda daftar.
///
/// [start]/[end] adalah rentang baris di dalam teks polos [source]. Mode baca
/// memakai [selectable] agar teks bisa dipilih; pratinjau kartu memakai teks
/// biasa dan [maxLines] agar tinggi kartu tetap ringkas.
Widget noteLineView({
  required String source,
  required List<NoteFormat> formats,
  required String line,
  required TextStyle style,
  required int start,
  required int end,
  int? maxLines,
  bool selectable = true,
}) {
  final info = parseNoteListLine(line);
  final contentStart = start + (info?.prefix.length ?? 0);
  final span = noteTextSpan(
    text: source,
    formats: formats,
    base: style,
    start: contentStart,
    end: end,
  );
  final align = noteTextAlignOf(noteAlignmentAt(formats, contentStart));
  final Widget content;
  if (end > contentStart) {
    content = selectable
        ? SelectableText.rich(span, maxLines: maxLines, textAlign: align)
        : Text.rich(
            span,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
          );
  } else {
    content = SizedBox(
      height: (style.fontSize ?? AppTokens.fs14) * (style.height ?? 1.5),
    );
  }
  if (info == null) return content;
  return NoteLineLayout(
    level: info.level,
    marker: info.ordered ? '${info.number}.' : noteBulletMarker,
    style: style,
    child: content,
  );
}

/// Pratinjau isi catatan untuk kartu daftar/pencarian.
///
/// Memakai aturan yang sama dengan mode baca: format teks (tebal, miring,
/// warna, ukuran), gaya kutipan, dan parit penanda daftar butir/bernomor.
/// Pratinjau dibatasi [maxLines] baris agar kartu tetap ringkas.
class NoteBodyPreview extends StatelessWidget {
  const NoteBodyPreview(this.body, {this.style, this.maxLines = 3, super.key});

  final String body;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final parsed = parseNotePreview(body);
    if (parsed.text.trim().isEmpty) return const SizedBox.shrink();
    final base = (style ?? AppText.body13).copyWith(
      height: 1.45,
      color: AppTokens.textOf(context),
    );
    final lines = parsed.text.split('\n');
    final hasQuote = parsed.quoteLines.any((q) => q);
    final hasList = lines.any((line) => parseNoteListLine(line) != null);
    if (!hasQuote && !hasList) {
      // Paragraf biasa tetap membungkus sampai batas baris kartu.
      return Text.rich(
        noteTextSpan(text: parsed.text, formats: parsed.formats, base: base),
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }

    final quoteBase = noteQuoteStyle(base);
    final blocks = <Widget>[];
    var index = 0;
    var offset = 0;
    var used = 0;
    while (index < lines.length && used < maxLines) {
      final quote =
          index < parsed.quoteLines.length && parsed.quoteLines[index];
      if (quote) {
        final rows = <Widget>[];
        while (index < lines.length &&
            index < parsed.quoteLines.length &&
            parsed.quoteLines[index] &&
            used < maxLines) {
          final start = offset;
          final end = offset + lines[index].length;
          rows.add(
            noteLineView(
              source: parsed.text,
              formats: parsed.formats,
              line: lines[index],
              style: quoteBase,
              start: start,
              end: end,
              maxLines: 1,
              selectable: false,
            ),
          );
          offset += lines[index].length + 1;
          index++;
          used++;
        }
        blocks.add(NoteQuoteBlock(children: rows));
      } else {
        final start = offset;
        final end = offset + lines[index].length;
        blocks.add(
          noteLineView(
            source: parsed.text,
            formats: parsed.formats,
            line: lines[index],
            style: base,
            start: start,
            end: end,
            maxLines: 1,
            selectable: false,
          ),
        );
        offset += lines[index].length + 1;
        index++;
        used++;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }
}
