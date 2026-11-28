import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/note_markup.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/collection_cards.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/kit.dart';
import '../reader/highlight_store.dart';

/// Layar Cari: hasil dibagi Ayat / Catatan / Bookmark (mockup 15).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final controller = TextEditingController();
  String query = '';

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: const AppTopBar(title: 'Cari'),
      body: Observer(
        builder: (_) {
          final bible = scope.bible;
          final store = scope.highlights;
          final q = query.toLowerCase();
          final notes = q.isEmpty
              ? const []
              : store.notes
                    .where((n) => n.body.toLowerCase().contains(q))
                    .toList();
          final bookmarks = q.isEmpty
              ? const []
              : store.bookmarks
                    .where(
                      (b) => (store.verseLabels[b.verseId] ?? '')
                          .toLowerCase()
                          .contains(q),
                    )
                    .toList();
          final total =
              bible.searchResults.length + notes.length + bookmarks.length;

          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space16,
              AppTokens.space16,
              AppTokens.space16,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SearchField(
                  controller: controller,
                  hint: 'Cari ayat, perikop, catatan, bookmark',
                  height: 44,
                  onChanged: (v) {
                    setState(() => query = v);
                    bible.search(v);
                  },
                  trailing: query.isEmpty
                      ? null
                      : GestureDetector(
                          onTap: () {
                            controller.clear();
                            setState(() => query = '');
                            bible.search('');
                          },
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: AppTokens.textFaint,
                          ),
                        ),
                ),
                const SizedBox(height: AppTokens.space12),
                if (query.length >= 2)
                  Text(
                    '$total hasil untuk “$query” · ${bible.translation}',
                    style: AppText.meta11,
                  ),
                const SizedBox(height: AppTokens.space12),
                Expanded(
                  child: query.length < 2
                      ? const EmptyState(
                          icon: Icons.search,
                          title: 'Mulai mengetik',
                          message:
                              'Cari ayat, perikop, catatan, atau bookmark.',
                        )
                      : ListView(
                          padding: const EdgeInsets.only(
                            bottom: AppTokens.space16,
                          ),
                          children: [
                            if (bible.searchResults.isNotEmpty) ...[
                              const SectionLabel('Ayat'),
                              const SizedBox(height: AppTokens.space8),
                              for (final v in bible.searchResults) ...[
                                _VerseResult(
                                  reference:
                                      '${_bookName(bible.books, v.bookId)} '
                                      '${v.chapter}:${v.verse} · '
                                      '${bible.translation}',
                                  text: v.verseText,
                                  pericope:
                                      (v.pericope ?? '').toLowerCase().contains(
                                        q,
                                      )
                                      ? v.pericope
                                      : null,
                                  query: query,
                                  onTap: () async {
                                    await bible.open(v.bookId, v.chapter);
                                    bible.rangeStart = v.verse;
                                    bible.rangeEnd = v.verse;
                                    if (context.mounted) context.go('/baca');
                                  },
                                ),
                                const SizedBox(height: AppTokens.space8),
                              ],
                              const SizedBox(height: AppTokens.space8),
                            ],
                            if (notes.isNotEmpty) ...[
                              const SectionLabel('Catatan'),
                              const SizedBox(height: AppTokens.space8),
                              for (final n in notes) ...[
                                SurfaceCard(
                                  onTap: () => context.push('/catatan/${n.id}'),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              noteReferenceLabel(
                                                store.verseLabels,
                                                n.verseId,
                                                n.refEndVerseId,
                                              ),
                                              style: AppText.cardRef,
                                            ),
                                          ),
                                          if ((store.tagsByNote[n.id] ?? [])
                                              .isNotEmpty)
                                            RefTag(
                                              label:
                                                  '#${store.tagsByNote[n.id]!.first.name}',
                                              muted: true,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: AppTokens.space6),
                                      if (n.title.trim().isNotEmpty) ...[
                                        Text(
                                          n.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.body13.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: AppTokens.textOf(context),
                                          ),
                                        ),
                                        const SizedBox(
                                          height: AppTokens.space4,
                                        ),
                                      ],
                                      Text(
                                        stripNoteMarkup(n.body),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.body13.copyWith(
                                          height: 1.45,
                                          color: AppTokens.textOf(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppTokens.space8),
                              ],
                              const SizedBox(height: AppTokens.space8),
                            ],
                            if (bookmarks.isNotEmpty) ...[
                              const SectionLabel('Bookmark'),
                              const SizedBox(height: AppTokens.space8),
                              for (final b in bookmarks) ...[
                                BookmarkCard(
                                  verseId: b.verseId,
                                  reference:
                                      store.verseLabels[b.verseId] ?? 'Ayat',
                                  endReference: b.refEndVerseId == null
                                      ? null
                                      : store.verseLabels[b.refEndVerseId],
                                  content: bible.db,
                                  tags: store.tagsByNote[b.verseId] ?? const [],
                                  highlightQuery: query,
                                  onTap: () async {
                                    final bookId = b.verseId ~/ 1000000;
                                    final chapter =
                                        (b.verseId % 1000000) ~/ 1000;
                                    await bible.open(bookId, chapter);
                                    bible.rangeStart = b.verseId % 1000;
                                    bible.rangeEnd =
                                        (b.refEndVerseId ?? b.verseId) % 1000;
                                    if (context.mounted) context.go('/baca');
                                  },
                                ),
                                const SizedBox(height: AppTokens.space8),
                              ],
                            ],
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _bookName(List<dynamic> books, int id) =>
      books.where((b) => b.id == id).map((b) => b.name).firstOrNull ?? 'Ayat';
}

class _VerseResult extends StatelessWidget {
  const _VerseResult({
    required this.reference,
    required this.text,
    required this.query,
    required this.onTap,
    this.pericope,
  });

  final String reference;
  final String text;
  final String query;
  final VoidCallback onTap;

  /// Diisi kalau hasil cocok lewat judul perikop, bukan teks ayat.
  final String? pericope;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (pericope != null) ...[
            Text(
              pericope!,
              style: AppText.meta11.copyWith(color: AppTokens.mutedOf(context)),
            ),
            const SizedBox(height: AppTokens.space4),
          ],
          Text(reference, style: AppText.cardRef),
          const SizedBox(height: AppTokens.space6),
          Text.rich(
            TextSpan(children: _spans(context)),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.body13.copyWith(
              height: 1.45,
              color: AppTokens.textOf(context),
            ),
          ),
        ],
      ),
    );
  }

  List<TextSpan> _spans(BuildContext context) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [TextSpan(text: text)];
    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final i = lower.indexOf(q, start);
      if (i < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (i > start) spans.add(TextSpan(text: text.substring(start, i)));
      spans.add(
        TextSpan(
          text: text.substring(i, i + q.length),
          style: TextStyle(
            backgroundColor: AppTokens.highlightOf(context),
            color: AppTokens.highlightInkOf(context),
          ),
        ),
      );
      start = i + q.length;
    }
    return spans;
  }
}
