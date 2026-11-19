import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart' as db;
import '../../shared/widgets/verse_row.dart';

/// Daftar ayat satu pasal, judul perikop ikut menggulir di atasnya.
class VerseList extends StatelessWidget {
  const VerseList({
    required this.pericope,
    required this.verses,
    required this.highlightColorOf,
    required this.isSelected,
    required this.onTapVerse,
    super.key,
  });

  final String pericope;
  final List<db.VerseRow> verses;
  final Color? Function(int verseId) highlightColorOf;
  final bool Function(dynamic verse) isSelected;
  final void Function(db.VerseRow verse) onTapVerse;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: verses.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Container(
            color: AppTokens.surfaceOf(context),
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space16,
              AppTokens.space16,
              AppTokens.space16,
              AppTokens.space8,
            ),
            child: Text(
              pericope,
              style: AppText.pericope,
            ),
          );
        }
        final v = verses[i - 1];
        final color = highlightColorOf(v.id);
        return VerseRow(
          number: v.verse,
          text: v.verseText,
          highlighted: color != null,
          highlightColor: color,
          selected: isSelected(v),
          onTap: () => onTapVerse(v),
        );
      },
    );
  }
}
