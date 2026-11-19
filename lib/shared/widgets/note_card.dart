import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import 'tag_chip.dart';

/// Kartu catatan di tab Koleksi. Tekan lama → mode pilih.
class NoteCard extends StatelessWidget {
  const NoteCard({
    required this.note,
    required this.reference,
    this.tags = const [],
    this.selected = false,
    this.selectionMode = false,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final NoteRow note;
  final String reference;
  final List<TagRow> tags;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: Container(
        margin: const EdgeInsets.only(bottom: AppTokens.space12),
        padding: const EdgeInsets.all(AppTokens.space12),
        decoration: BoxDecoration(
          color: selected
              ? AppTokens.primarySoft
              : (dark ? AppTokens.darkSurface : AppTokens.surface),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(
            color: selected ? AppTokens.primary : AppTokens.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (selectionMode) ...[
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    size: 18,
                    color: selected ? AppTokens.primary : AppTokens.textFaint,
                  ),
                  const SizedBox(width: AppTokens.space8),
                ],
                Expanded(
                  child: Text(
                    reference,
                    style: AppText.meta.copyWith(
                      color: AppTokens.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                Text(
                  _date(note.updatedAt),
                  style: AppText.meta.copyWith(fontSize: 10),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space6),
            Text(
              note.body,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(height: 1.45),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: AppTokens.space8),
              Wrap(
                spacing: AppTokens.space6,
                runSpacing: AppTokens.space6,
                children: [for (final t in tags) TagChip(label: t.name)],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}
