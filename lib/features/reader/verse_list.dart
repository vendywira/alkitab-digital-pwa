import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart' as db;
import '../../shared/widgets/verse_row.dart';

/// Daftar ayat satu pasal + navigasi pasal sebelumnya/berikutnya.
class VerseList extends StatelessWidget {
  const VerseList({
    required this.verses,
    required this.highlightColorOf,
    required this.isSelected,
    required this.onTapVerse,
    super.key,
  });

  final List<db.VerseRow> verses;
  final Color? Function(int verseId) highlightColorOf;
  final bool Function(dynamic verse) isSelected;
  final void Function(db.VerseRow verse) onTapVerse;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space8,
        AppTokens.space16,
        AppTokens.space24,
      ),
      itemCount: verses.length,
      itemBuilder: (context, i) {
        final v = verses[i];
        return VerseRow(
          number: v.verse,
          text: v.verseText,
          highlighted: highlightColorOf(v.id) != null,
          selected: isSelected(v),
          onTap: () => onTapVerse(v),
        );
      },
    );
  }
}
