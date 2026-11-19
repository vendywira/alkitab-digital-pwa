import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/empty_state.dart';

class HighlightsScreen extends StatelessWidget {
  const HighlightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).highlights;
    return Scaffold(
      appBar: AppTopBar(title: 'Sorotan Saya', showBack: true),
      body: Observer(
        builder: (_) {
          if (store.highlights.isEmpty) {
            return const EmptyState(
              icon: Icons.brush_outlined,
              title: 'Belum ada sorotan',
              message: 'Pilih warna dari Aksi Ayat.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppTokens.space16),
            itemCount: store.highlights.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final h = store.highlights[i];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: switch (h.color) {
                      'green' => const Color(0xFFC8E6C9),
                      'blue' => const Color(0xFFBBDEFB),
                      'pink' => const Color(0xFFF8BBD0),
                      _ => AppTokens.highlight,
                    },
                    shape: BoxShape.circle,
                  ),
                ),
                title: Text(
                  store.verseLabels[h.verseId] ?? 'Ayat',
                  style: AppText.body,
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
