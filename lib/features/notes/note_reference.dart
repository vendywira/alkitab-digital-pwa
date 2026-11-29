import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../core/db/user_db.dart';
import '../../shared/note_markup.dart' show stripNoteMarkup;
import '../reader/highlight_store.dart' show noteReferenceLabel, verseLabelFor;

/// Judul tampilan: judul catatan, atau label referensi pertama.
String noteDisplayTitle(
  NoteRow note,
  List<NoteReferenceRow> references,
  Map<int, String> labels,
) {
  final title = note.title.trim();
  if (title.isNotEmpty) return title;
  if (references.isNotEmpty) {
    final first = references.first;
    final label = noteReferenceLabel(
      labels,
      first.startVerseId,
      first.endVerseId,
    );
    if (label.trim().isNotEmpty) return label;
  }
  return 'Catatan tanpa judul';
}

/// Label referensi dari baris referensi + peta label ayat global.
String referenceLabelOf(NoteReferenceRow reference, Map<int, String> labels) =>
    noteReferenceLabel(labels, reference.startVerseId, reference.endVerseId);

/// Judul ringkas untuk kartu: referensi pertama, atau judul/judul default.
String noteCardTitle(
  NoteRow note,
  List<NoteReferenceRow> references,
  Map<int, String> labels,
) => references.isEmpty
    ? noteDisplayTitle(note, references, labels)
    : referenceLabelOf(references.first, labels);

/// Kartu blok firman: label + teks ayat, opsional bisa diketuk/dihapus.
class NoteReferenceCard extends StatelessWidget {
  const NoteReferenceCard({
    super.key,
    required this.reference,
    this.onTap,
    this.onRemove,
  });

  final NoteReferenceRow reference;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final names = {for (final b in scope.bible.books) b.id: b.name};
    final labels = <int, String>{...scope.highlights.verseLabels};
    labels.putIfAbsent(
      reference.startVerseId,
      () => verseLabelFor(names, reference.startVerseId),
    );
    final endId = reference.endVerseId;
    if (endId != null) {
      labels.putIfAbsent(endId, () => verseLabelFor(names, endId));
    }
    final label = noteReferenceLabel(
      labels,
      reference.startVerseId,
      reference.endVerseId,
    );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppTokens.space6),
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space12,
        AppTokens.space8,
        AppTokens.space8,
        AppTokens.space12,
      ),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radius10),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.menu_book_outlined,
                  size: 15,
                  color: AppTokens.primary,
                ),
                const SizedBox(width: AppTokens.space6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.cardRef.copyWith(color: AppTokens.primary),
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    key: const Key('remove-note-reference'),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: onRemove,
                  )
                else if (onTap != null)
                  const Icon(Icons.arrow_forward_ios, size: 12),
              ],
            ),
            const SizedBox(height: AppTokens.space6),
            FutureBuilder<List<VerseRow>>(
              future: scope.bible.db.versesBetween(
                reference.startVerseId,
                reference.endVerseId ?? reference.startVerseId,
              ),
              builder: (context, snap) {
                final verses = snap.data ?? const <VerseRow>[];
                if (verses.isEmpty) {
                  return Text(
                    '…',
                    style: AppText.body13.copyWith(
                      color: AppTokens.textOf(context),
                    ),
                  );
                }
                final text = verses
                    .map((v) => '${v.verse}. ${v.verseText}')
                    .join(' ');
                return Text(
                  stripNoteMarkup(text),
                  style: AppText.body13.copyWith(
                    height: 1.45,
                    color: AppTokens.textOf(context),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
