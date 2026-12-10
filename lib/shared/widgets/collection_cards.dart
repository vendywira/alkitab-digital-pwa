import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../core/db/user_db.dart';
import 'kit.dart';
import 'note_formatting.dart';

const _swatches = {
  'yellow': AppTokens.highlight,
  'green': AppTokens.swatchGreen,
  'blue': AppTokens.swatchBlue,
  'pink': AppTokens.swatchPink,
};

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// "1 suara · 1 foto · 1 video" dari daftar lampiran.
String mediaSummary(List<AttachmentRow> items) {
  int of(String kind) => items.where((a) => a.kind == kind).length;
  final parts = <String>[
    if (of('voice') > 0) '${of('voice')} suara',
    if (of('photo') > 0) '${of('photo')} foto',
    if (of('video') > 0) '${of('video')} video',
  ];
  return parts.join(' · ');
}

/// Chip tag + tombol `+ Tag` yang bisa diketuk.
class _TagChips extends StatelessWidget {
  const _TagChips({required this.tags, this.onTagTap});

  final List<TagRow> tags;
  final VoidCallback? onTagTap;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty && onTagTap == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.space6),
      child: Wrap(
        spacing: AppTokens.space6,
        runSpacing: AppTokens.space4,
        children: [
          for (final t in tags) RefTag(label: '#${t.name}', muted: true),
          if (onTagTap != null)
            GestureDetector(
              onTap: onTagTap,
              child: const RefTag(label: '+ Tag'),
            ),
        ],
      ),
    );
  }
}

/// Kartu catatan di tab Koleksi (mockup 7/8).
class NoteCard extends StatelessWidget {
  const NoteCard({
    required this.note,
    required this.title,
    this.reference = '',
    this.referenceCount = 0,
    this.tags = const [],
    this.attachments = const [],
    this.selected = false,
    this.selectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onTagTap,
    super.key,
  });

  final NoteRow note;
  final String title;
  final String reference;
  final int referenceCount;
  final List<TagRow> tags;
  final List<AttachmentRow> attachments;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onTagTap;

  @override
  Widget build(BuildContext context) {
    final media = mediaSummary(attachments);
    return SurfaceCard(
      onTap: onTap,
      onLongPress: onLongPress,
      highlighted: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (selectionMode) ...[
                _Check(checked: selected),
                const SizedBox(width: AppTokens.space8),
              ],
              Expanded(
                child: Text(
                  reference.isEmpty ? title : reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardRef,
                ),
              ),
              if (referenceCount > 1)
                RefTag(label: '+${referenceCount - 1} ayat'),
            ],
          ),
          const SizedBox(height: AppTokens.space6),
          if (note.title.trim().isNotEmpty) ...[
            Text(
              note.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTokens.fontFamily,
                fontSize: AppTokens.fs15,
                fontWeight: FontWeight.bold,
                color: AppTokens.textOf(context),
              ),
            ),
            const SizedBox(height: AppTokens.space4),
          ],
          NoteBodyPreview(note.body, style: AppText.body13),
          _TagChips(tags: tags, onTagTap: onTagTap),
          const SizedBox(height: AppTokens.space6),
          Row(
            children: [
              Text('${shortDate(note.updatedAt)} · TB', style: AppText.meta11),
              if (media.isNotEmpty) ...[
                const SizedBox(width: AppTokens.space6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space6,
                    vertical: AppTokens.space2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTokens.isDark(context)
                        ? AppTokens.darkSurface
                        : AppTokens.bg,
                    borderRadius: BorderRadius.circular(AppTokens.radius6),
                    border: Border.all(color: AppTokens.borderOf(context)),
                  ),
                  child: Text(
                    media,
                    style: AppText.meta10.copyWith(fontSize: AppTokens.fs10),
                  ),
                ),
              ],
              if (note.importedFrom != null) ...[
                const SizedBox(width: AppTokens.space6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space6,
                    vertical: AppTokens.space2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTokens.highlight,
                    borderRadius: BorderRadius.circular(AppTokens.radius6),
                  ),
                  child: Text(
                    'Impor',
                    style: AppText.meta10.copyWith(
                      fontSize: AppTokens.fs10,
                      fontWeight: FontWeight.bold,
                      color: AppTokens.importInk,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// "Kejadian 1:1–3" dari label ayat awal & akhir bookmark.
String bookmarkReference(String start, String? end) {
  if (end == null || end == start) return start;
  final i = start.lastIndexOf(':');
  final j = end.lastIndexOf(':');
  if (i > 0 && j > 0 && start.substring(0, i) == end.substring(0, j)) {
    return '$start–${end.substring(j + 1)}';
  }
  return '$start–$end';
}

/// Kartu bookmark: ref + ikon bookmark, isi ayat, tag.
class BookmarkCard extends StatelessWidget {
  const BookmarkCard({
    required this.verseId,
    required this.reference,
    this.endReference,
    required this.content,
    this.verse,
    this.tags = const [],
    this.highlightQuery = '',
    this.selected = false,
    this.selectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onTagTap,
    super.key,
  });

  final int verseId;
  final String reference;

  /// Label ayat terakhir untuk bookmark rentang.
  final String? endReference;
  final ContentDb content;

  /// Ayat yang sudah diambil batch (opsional). Bila ada, tidak perlu query.
  final VerseRow? verse;
  final List<TagRow> tags;
  final String highlightQuery;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onTagTap;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      onLongPress: onLongPress,
      highlighted: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (selectionMode) ...[
                _Check(checked: selected),
                const SizedBox(width: AppTokens.space8),
              ],
              Expanded(
                child: Text(
                  bookmarkReference(reference, endReference),
                  style: AppText.cardRef,
                ),
              ),
              const Icon(Icons.bookmark, size: 16, color: AppTokens.primary),
            ],
          ),
          const SizedBox(height: AppTokens.space6),
          _VerseBody(
            verseId: verseId,
            verse: verse,
            query: highlightQuery,
            maxLines: 3,
          ),
          _TagChips(tags: tags, onTagTap: onTagTap),
        ],
      ),
    );
  }
}

/// Kartu sorotan: ref + tanggal, band warna, footer lokasi.
class HighlightCard extends StatelessWidget {
  const HighlightCard({
    required this.verseId,
    required this.reference,
    this.endReference,
    required this.content,
    this.verse,
    required this.colorName,
    required this.date,
    this.tags = const [],
    this.selected = false,
    this.selectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onTagTap,
    super.key,
  });

  final int verseId;
  final String reference;

  /// Label ayat terakhir untuk sorotan rentang.
  final String? endReference;
  final ContentDb content;

  /// Ayat yang sudah diambil batch (opsional). Bila ada, tidak perlu query.
  final VerseRow? verse;
  final String colorName;
  final DateTime date;
  final List<TagRow> tags;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onTagTap;

  @override
  Widget build(BuildContext context) {
    final band = AppTokens.isDark(context)
        ? AppTokens.accent
        : (_swatches[colorName] ?? AppTokens.highlight);
    final chapterLabel = reference.split(':').first;
    return SurfaceCard(
      radius: AppTokens.radius14,
      onTap: onTap,
      onLongPress: onLongPress,
      highlighted: selected,
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space14,
        AppTokens.space12,
        AppTokens.space14,
        AppTokens.space12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (selectionMode) ...[
                _Check(checked: selected),
                const SizedBox(width: AppTokens.space8),
              ],
              Expanded(
                child: Text(
                  bookmarkReference(reference, endReference),
                  style: AppText.cardRef.copyWith(fontSize: AppTokens.fs12),
                ),
              ),
              Text(
                shortDate(date),
                style: AppText.meta10.copyWith(fontSize: AppTokens.fs10),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space6,
              vertical: AppTokens.space4,
            ),
            decoration: BoxDecoration(
              color: band,
              borderRadius: BorderRadius.circular(AppTokens.radius4),
            ),
            child:             _VerseBody(
              verseId: verseId,
              verse: verse,
              color: AppTokens.highlightInkOf(context),
              fontSize: AppTokens.fs12,
              maxLines: 2,
            ),
          ),
          _TagChips(tags: tags, onTagTap: onTagTap),
          const SizedBox(height: AppTokens.space6),
          Text(
            '$chapterLabel · disorot ${shortDate(date)}',
            style: AppText.meta10.copyWith(fontSize: AppTokens.fs10),
          ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: checked ? AppTokens.primary : AppTokens.surfaceOf(context),
        border: Border.all(
          color: checked ? AppTokens.primary : AppTokens.borderOf(context),
        ),
      ),
      child: checked
          ? const Icon(Icons.check, size: 12, color: Colors.white)
          : null,
    );
  }
}

/// Teks ayat dari `alkitab_content.db`, dengan kata kunci disorot.
class _VerseBody extends StatelessWidget {
  const _VerseBody({
    required this.verseId,
    this.verse,
    this.query = '',
    this.color,
    this.fontSize = AppTokens.fs13,
    this.maxLines = 3,
  });

  final int verseId;

  /// Ayat yang sudah diambil batch; bila ada, render langsung. Kartu Koleksi
  /// tidak lagi mengambil per ayat agar tidak ada query N+1.
  final VerseRow? verse;
  final String query;
  final Color? color;
  final double fontSize;
  final int maxLines;

  Widget _text(BuildContext context, String text) => Text.rich(
        TextSpan(children: _spans(context, text)),
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: AppText.body13.copyWith(
          fontSize: fontSize,
          height: 1.45,
          color: color ?? AppTokens.textOf(context),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final provided = verse;
    if (provided != null) {
      return _text(context, provided.verseText);
    }
    return Text(
      '…',
      style: AppText.body13.copyWith(
        fontSize: fontSize,
        color: color ?? AppTokens.textOf(context),
      ),
    );
  }

  List<TextSpan> _spans(BuildContext context, String text) {
    final q = query.trim();
    if (q.isEmpty) return [TextSpan(text: text)];
    final lower = text.toLowerCase();
    final key = q.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final i = lower.indexOf(key, start);
      if (i < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (i > start) spans.add(TextSpan(text: text.substring(start, i)));
      spans.add(
        TextSpan(
          text: text.substring(i, i + key.length),
          style: TextStyle(
            backgroundColor: AppTokens.highlightOf(context),
            color: AppTokens.highlightInkOf(context),
          ),
        ),
      );
      start = i + key.length;
    }
    return spans;
  }
}
