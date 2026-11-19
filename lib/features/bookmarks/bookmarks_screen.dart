import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/empty_state.dart';

class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).highlights;
    return Scaffold(
      appBar: AppTopBar(title: 'Bookmark Saya', showBack: true),
      body: Observer(
        builder: (_) {
          if (store.bookmarks.isEmpty) {
            return const EmptyState(
              icon: Icons.bookmark_border,
              title: 'Belum ada bookmark',
              message: 'Tandai ayat dari layar Baca.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppTokens.space16),
            itemCount: store.bookmarks.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final b = store.bookmarks[i];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bookmark, color: AppTokens.primary),
                title: Text(
                  store.verseLabels[b.verseId] ?? 'Ayat',
                  style: AppText.body,
                ),
                subtitle: Text(
                  'Disimpan ${b.createdAt.day}/${b.createdAt.month}/${b.createdAt.year}',
                  style: AppText.meta,
                ),
                onTap: () => context.go('/baca'),
              );
            },
          );
        },
      ),
    );
  }
}
