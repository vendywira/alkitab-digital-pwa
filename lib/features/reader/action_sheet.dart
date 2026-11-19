import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../shared/widgets/sheet.dart';
import '../audio_player/audio_sheet.dart';
import 'reader_screen.dart';
import 'share_sheet.dart';

/// Sheet Aksi Ayat: 4 swatch sorotan + Bookmark / Catatan / Bagikan / Dengar.
Future<void> showVerseActions(
  BuildContext context, {
  required VerseRow verse,
  required String reference,
}) {
  final scope = AppScope.of(context);
  final current = scope.highlights.highlights
      .where((h) => h.verseId == verse.id)
      .map((h) => h.color)
      .firstOrNull;

  return showAppSheet<void>(
    context,
    child: SingleChildScrollView(
      child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(reference, style: AppText.sheetTitle),
        const SizedBox(height: AppTokens.space6),
        Text(
          verse.verseText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.meta.copyWith(height: 1.4),
        ),
        const SizedBox(height: AppTokens.space16),
        Row(
          children: [
            for (final entry in highlightSwatches.entries) ...[
              InkWell(
                key: Key('swatch-${entry.key}'),
                onTap: () async {
                  await scope.highlights.setHighlight(
                    verse.id,
                    current == entry.key ? null : entry.key,
                  );
                  if (context.mounted) Navigator.of(context).pop();
                },
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: entry.value,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: current == entry.key
                          ? AppTokens.primary
                          : AppTokens.border,
                      width: current == entry.key ? 2 : 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.space12),
            ],
            const Spacer(),
          ],
        ),
        const SizedBox(height: AppTokens.space8),
        const Divider(height: 1),
        SheetAction(
          icon: Icons.bookmark_border,
          label: 'Bookmark',
          onTap: () async {
            await scope.highlights.toggleBookmark(verse.id);
            if (context.mounted) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Bookmark diperbarui')),
              );
            }
          },
        ),
        SheetAction(
          icon: Icons.edit_outlined,
          label: 'Catatan',
          onTap: () {
            Navigator.of(context).pop();
            context.push('/catatan/baru?verseId=${verse.id}&ref=$reference');
          },
        ),
        SheetAction(
          icon: Icons.ios_share,
          label: 'Bagikan',
          onTap: () {
            Navigator.of(context).pop();
            showShareSheet(context, reference: reference, verseText: verse.verseText);
          },
        ),
        SheetAction(
          icon: Icons.headphones_outlined,
          label: 'Dengar',
          onTap: () {
            Navigator.of(context).pop();
            showAudioSheet(context);
          },
        ),
      ],
      ),
    ),
  );
}
