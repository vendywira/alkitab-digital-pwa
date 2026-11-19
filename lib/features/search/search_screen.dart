import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/verse_row.dart';

/// Layar Cari: satu kata kunci, hasil dibagi Ayat / Catatan / Bookmark.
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
          final highlights = scope.highlights;
          final q = query.toLowerCase();
          final notes = q.isEmpty
              ? const []
              : highlights.notes
                  .where((n) => n.body.toLowerCase().contains(q))
                  .toList();
          final bookmarks = q.isEmpty
              ? const []
              : highlights.bookmarks
                  .where((b) => (highlights.verseLabels[b.verseId] ?? '')
                      .toLowerCase()
                      .contains(q))
                  .toList();
          final total =
              bible.searchResults.length + notes.length + bookmarks.length;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: TextField(
                  controller: controller,
                  onChanged: (v) {
                    setState(() => query = v);
                    bible.search(v);
                  },
                  decoration: InputDecoration(
                    hintText: 'Cari ayat, catatan, bookmark',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              controller.clear();
                              setState(() => query = '');
                              bible.search('');
                            },
                          ),
                    filled: true,
                    fillColor: AppTokens.primarySoft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (query.length >= 2)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space16,
                  ),
                  child: Text('$total hasil untuk "$query"', style: AppText.meta),
                ),
              Expanded(
                child: query.length < 2
                    ? const EmptyState(
                        icon: Icons.search,
                        title: 'Mulai mengetik',
                        message: 'Cari ayat, catatan, atau bookmark.',
                      )
                    : ListView(
                        padding: const EdgeInsets.all(AppTokens.space16),
                        children: [
                          _section('Ayat', bible.searchResults.length),
                          for (final v in bible.searchResults)
                            VerseRow(
                              number: v.verse,
                              text: v.verseText,
                              highlighted: false,
                              onTap: () async {
                                await bible.open(v.bookId, v.chapter);
                                if (context.mounted) context.go('/baca');
                              },
                            ),
                          _section('Catatan', notes.length),
                          for (final n in notes)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                highlights.verseLabels[n.verseId] ?? 'Catatan',
                                style: AppText.meta.copyWith(
                                  color: AppTokens.primary,
                                ),
                              ),
                              subtitle: Text(n.body, maxLines: 2),
                            ),
                          _section('Bookmark', bookmarks.length),
                          for (final b in bookmarks)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.bookmark,
                                size: 18,
                                color: AppTokens.primary,
                              ),
                              title: Text(
                                highlights.verseLabels[b.verseId] ?? 'Ayat',
                                style: AppText.body,
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _section(String title, int count) => Padding(
        padding: const EdgeInsets.only(
          top: AppTokens.space16,
          bottom: AppTokens.space6,
        ),
        child: Row(
          children: [
            Text(title, style: AppText.pericope.copyWith(fontSize: 15)),
            const SizedBox(width: AppTokens.space6),
            Text('$count', style: AppText.meta),
          ],
        ),
      );
}
