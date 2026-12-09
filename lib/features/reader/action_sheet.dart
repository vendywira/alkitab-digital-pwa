import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';
import '../audio_player/audio_sheet.dart';
import '../notes/manage_tags_sheet.dart';
import 'reader_screen.dart';
import 'share_sheet.dart';

/// Sheet Aksi Ayat: pratinjau, 4 swatch 40 px, lalu 4 tombol aksi.
Future<void> showVerseActions(
  BuildContext context, {
  required VerseRow verse,
  required String reference,
  String previewText = '',
}) {
  final scope = AppScope.of(context);
  final text = previewText.isEmpty ? verse.verseText : previewText;

  return showAppSheet<void>(
    context,
    title: reference,
    child: Observer(
      builder: (_) {
        final current = scope.highlights.highlightAt(verse.id)?.color;
        final bookmark = scope.highlights.bookmarkAt(verse.id);
        final bookmarked = bookmark != null;
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(AppTokens.space12),
                decoration: BoxDecoration(
                  color: AppTokens.isDark(context)
                      ? AppTokens.darkSurface
                      : AppTokens.bg,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: Text(
                  text,
                  style: AppText.body14.copyWith(
                    height: 1.45,
                    color: AppTokens.textOf(context),
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                'Warna highlight',
                style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
              ),
              const SizedBox(height: AppTokens.space8),
              Row(
                children: [
                  for (final entry in highlightSwatches.entries) ...[
                    _Swatch(
                      key: Key('swatch-${entry.key}'),
                      color: entry.value,
                      selected: current == entry.key,
                      // Ayat dalam rentang sorotan diperlakukan sebagai satu
                      // kesatuan, sama seperti bookmark.
                      onTap: () => scope.highlights.setHighlight(
                        verse.id,
                        current == entry.key ? null : entry.key,
                      ),
                    ),
                    const SizedBox(width: AppTokens.space8),
                  ],
                ],
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                'Tag ayat',
                style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
              ),
              const SizedBox(height: AppTokens.space8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in scope.highlights.tags)
                      TagChip(
                        label: '#${t.name}',
                        selected:
                            (scope.highlights.tagsByVerse[verse.id] ?? []).any(
                              (x) => x.id == t.id,
                            ),
                        onTap: () {
                          final ids = <int>[
                            for (final x
                                in scope.highlights.tagsByVerse[verse.id] ?? [])
                              x.id,
                          ];
                          ids.contains(t.id) ? ids.remove(t.id) : ids.add(t.id);
                          scope.highlights.setVerseTags(verse.id, ids);
                        },
                      ),
                    TagChip(
                      key: const Key('verse-tag-add'),
                      label: '+ Tag',
                      onTap: () =>
                          showManageTagsSheet(context, verseIds: [verse.id]),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Row(
                children: [
                  _ActionBox(
                    icon: bookmarked ? Icons.bookmark : Icons.bookmark_border,
                    label: 'Bookmark',
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      // Mengetuk ayat dalam rentang bookmark menghapus
                      // seluruh rentangnya, bukan menambah bookmark baru.
                      await scope.highlights.toggleBookmark(
                        bookmark?.verseId ?? verse.id,
                      );
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            bookmarked
                                ? 'Bookmark dihapus'
                                : 'Ayat ditandai sebagai bookmark',
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: AppTokens.space4),
                  _ActionBox(
                    icon: Icons.edit_outlined,
                    label: 'Catatan',
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(
                        '/catatan/baru?verseId=${verse.id}&ref=$reference',
                      );
                    },
                  ),
                  const SizedBox(width: AppTokens.space4),
                  _ActionBox(
                    icon: Icons.menu_book_outlined,
                    label: 'Tafsiran',
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(
                        '/tafsiran/${verse.bookId}/${verse.chapter}/${verse.verse}'
                        '?ref=${Uri.encodeComponent(reference)}',
                      );
                    },
                  ),
                  const SizedBox(width: AppTokens.space4),
                  _ActionBox(
                    icon: Icons.ios_share,
                    label: 'Bagikan',
                    onTap: () {
                      Navigator.of(context).pop();
                      showShareSheet(
                        context,
                        reference: reference,
                        verseText: text,
                        translationId: scope.downloads.activeTranslation,
                        bookId: verse.bookId,
                        chapter: verse.chapter,
                        verse: verse.verse,
                        translation: scope.bible.translation,
                      );
                    },
                  ),
                  if (scope.audio.hasTimings &&
                      scope.audio.supportsBook(
                        verse.bookId,
                        scope.bible.testamentOf(verse.bookId),
                      )) ...[
                    const SizedBox(width: AppTokens.space4),
                    _ActionBox(
                      icon: Icons.headphones_outlined,
                      label: 'Dengarkan',
                      onTap: () async {
                        final scope = AppScope.of(context);
                        Navigator.of(context).pop();
                        // Pastikan pasal ayat ini tampil agar sorotannya terlihat.
                        if (scope.bible.bookId != verse.bookId ||
                            scope.bible.chapter != verse.chapter) {
                          await scope.bible.open(verse.bookId, verse.chapter);
                        }
                        if (!context.mounted) return;
                        unawaited(
                          scope.audio.playVerse(
                            translationId: scope.downloads.activeTranslation,
                            bookId: verse.bookId,
                            chapter: verse.chapter,
                            verse: verse.verse,
                          ),
                        );
                        showAudioSheet(
                          context,
                          bookId: verse.bookId,
                          chapter: verse.chapter,
                        );
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              Text(
                'Ketuk ayat lain di layar untuk ubah rentang. Ketuk swatch lagi '
                'untuk hapus highlight.',
                style: AppText.meta11.copyWith(color: AppTokens.textFaint),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(
            color: selected ? AppTokens.accent : AppTokens.borderOf(context),
            width: selected ? 2 : 1,
          ),
        ),
      ),
    );
  }
}

class _ActionBox extends StatelessWidget {
  const _ActionBox({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 65,
          decoration: BoxDecoration(
            color: AppTokens.surfaceOf(context),
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(color: AppTokens.borderOf(context)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: AppTokens.primary),
              const SizedBox(height: AppTokens.space6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.meta11.copyWith(
                  fontSize: AppTokens.fs11,
                  color: AppTokens.textOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
