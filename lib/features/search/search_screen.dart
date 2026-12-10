import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart' show BookRow, VerseRow;
import '../../core/parser/book_aliases.dart';
import '../../core/parser/reference_parser.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/collection_cards.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/note_formatting.dart';
import '../notes/note_reference.dart';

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
          // Ketikan yang berbentuk referensi ("Yoh 3:16", "Kej 1") juga
          // dianggap hasil: langsung bisa dibuka di layar Baca.
          // Nama kitab saja ("Yohanes") = pasal 1 ayat 1.
          final ref = q.length >= 2 ? parseReferenceOrBook(query) : null;
          final refLabel = ref == null
              ? null
              : formatReference(
                  resolveBookName(ref.bookQuery) ?? '',
                  ref.chapter,
                  ref.startVerse,
                  ref.endVerse,
                );
          // Referensi tidak persis ("samuel", "samuel 2") tetap memberi
          // saran nama kitab.
          final bookHits = ref == null
              ? _bookHits(bible.books, query)
              : const <BookHit>[];
          final total =
              bible.searchResults.length +
              notes.length +
              bookmarks.length +
              (ref == null ? 0 : 1) +
              bookHits.length;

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
                  hint: 'Cari ayat, pasal, catatan, bookmark',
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
                              'Cari ayat, pasal (mis. Yohanes 3:16), catatan, '
                              'atau bookmark.',
                        )
                      : ListView(
                          padding: const EdgeInsets.only(
                            bottom: AppTokens.space16,
                          ),
                          children: [
                            if ((ref != null && refLabel != null) ||
                                bookHits.isNotEmpty) ...[
                              const SectionLabel('Referensi'),
                              const SizedBox(height: AppTokens.space8),
                              if (ref != null && refLabel != null) ...[
                                SurfaceCard(
                                  key: const Key('search-reference'),
                                  onTap: () async {
                                    await bible.openReference(ref);
                                    if (context.mounted) context.go('/baca');
                                  },
                                  child: _RefRow(
                                    title: refLabel,
                                    sub: ref.wholeChapter
                                        ? 'Buka seluruh pasal'
                                        : 'Buka ayat di layar Baca',
                                  ),
                                ),
                                const SizedBox(height: AppTokens.space8),
                              ],
                              for (final hit in bookHits) ...[
                                SurfaceCard(
                                  key: Key('search-book-${hit.book.id}'),
                                  onTap: () async {
                                    final typedChapter = RegExp(
                                      r'\s\d+\s*$',
                                    ).hasMatch(query.trim());
                                    if (!typedChapter) {
                                      // Nama kitab saja: buka pasal 1 ayat 1.
                                      await bible.openVerse(hit.book.id, 1, 1);
                                      if (context.mounted) {
                                        context.go('/baca');
                                      }
                                      return;
                                    }
                                    // Sudah ada pasal: lengkapi kolom cari
                                    // agar pengguna bisa lanjut ketik ayat.
                                    final next = completeBookQuery(
                                      query,
                                      hit.book.name,
                                    );
                                    controller.value = TextEditingValue(
                                      text: next,
                                      selection: TextSelection.collapsed(
                                        offset: next.length,
                                      ),
                                      composing: TextRange.empty,
                                    );
                                    setState(() => query = next);
                                    bible.search(next);
                                    // Fokus kembali tidak boleh menyeleksi
                                    // semua teks; kursor tetap di akhir.
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) {
                                          if (!mounted) return;
                                          controller.selection =
                                              TextSelection.collapsed(
                                                offset: controller.text.length,
                                              );
                                        });
                                  },
                                  child: _RefRow(
                                    title: hit.book.name,
                                    sub:
                                        RegExp(
                                          r'\s\d+\s*$',
                                        ).hasMatch(query.trim())
                                        ? 'Lengkapi ayat'
                                        : 'Buka pasal 1 ayat 1',
                                  ),
                                ),
                                const SizedBox(height: AppTokens.space8),
                              ],
                            ],
                            if (bible.searchResults.isNotEmpty) ...[
                              const SectionLabel('Ayat'),
                              const SizedBox(height: AppTokens.space8),
                              for (final v in bible.searchResults) ...[
                                _VerseResult(
                                  key: Key('search-verse-${v.id}'),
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
                                    // Sorot ayat dan bawa ke paling atas layar.
                                    await bible.openVerse(
                                      v.bookId,
                                      v.chapter,
                                      v.verse,
                                    );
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
                                              noteCardTitle(
                                                n,
                                                store.referencesByNote[n.id] ??
                                                    const [],
                                                store.verseLabels,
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
                                      NoteBodyPreview(
                                        n.body,
                                        maxLines: 2,
                                        style: AppText.body13,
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
                              FutureBuilder<Map<int, VerseRow>>(
                                future: bible.db.versesByIds(
                                  bookmarks.map((b) => b.verseId),
                                ).then((rows) => {for (final r in rows) r.id: r}),
                                builder: (context, snap) {
                                  final verses =
                                      snap.data ?? const <int, VerseRow>{};
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (final b in bookmarks) ...[
                                        BookmarkCard(
                                          verseId: b.verseId,
                                          reference:
                                              store.verseLabels[b.verseId] ??
                                              'Ayat',
                                          endReference: b.refEndVerseId == null
                                              ? null
                                              : store.verseLabels[b.refEndVerseId],
                                          content: bible.db,
                                          verse: verses[b.verseId],
                                          tags:
                                              store.tagsByVerse[b.verseId] ??
                                              const [],
                                          highlightQuery: query,
                                          onTap: () async {
                                            final bookId = b.verseId ~/ 1000000;
                                            final chapter =
                                                (b.verseId % 1000000) ~/ 1000;
                                            await bible.openVerse(
                                              bookId,
                                              chapter,
                                              b.verseId % 1000,
                                            );
                                            bible.rangeEnd =
                                                (b.refEndVerseId ?? b.verseId) %
                                                1000;
                                            if (context.mounted) {
                                              context.go('/baca');
                                            }
                                          },
                                        ),
                                        const SizedBox(height: AppTokens.space8),
                                      ],
                                    ],
                                  );
                                },
                              ),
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

/// Saran kitab saat ketikan bukan referensi persis ("samuel", "samuel 2").
class BookHit {
  const BookHit(this.book, this.chapter);

  final BookRow book;
  final int chapter;
}

List<BookHit> _bookHits(List<BookRow> books, String query) {
  final byName = {for (final b in books) b.name: b};
  return [
    for (final hit in bookQueryHits(query))
      if (byName[hit.name] != null) BookHit(byName[hit.name]!, hit.chapter),
  ];
}

/// Baris referensi: ikon buku, judul, keterangan, chevron.
class _RefRow extends StatelessWidget {
  const _RefRow({required this.title, required this.sub});

  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.menu_book_outlined,
          size: 20,
          color: AppTokens.primary,
        ),
        const SizedBox(width: AppTokens.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: AppText.cardRef),
              const SizedBox(height: AppTokens.space2),
              Text(sub, style: AppText.meta11),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, size: 18, color: AppTokens.textFaint),
      ],
    );
  }
}

class _VerseResult extends StatelessWidget {
  const _VerseResult({
    required this.reference,
    required this.text,
    required this.query,
    required this.onTap,
    this.pericope,
    super.key,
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
