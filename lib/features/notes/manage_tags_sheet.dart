import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Kelola Tag. Bila `noteIds`/`verseIds` diberikan, tag berlaku untuk
/// item-item itu.
Future<void> showManageTagsSheet(
  BuildContext context, {
  List<int> noteIds = const [],
  List<int> verseIds = const [],
}) {
  final store = AppScope.of(context).highlights;
  final controller = TextEditingController();
  final total = noteIds.length + verseIds.length;

  return showAppSheet<void>(
    context,
    title: 'Kelola Tag',
    subtitle: total == 0
        ? 'Tag tersimpan di perangkat.'
        : 'Berlaku untuk $total item.',
    child: StatefulBuilder(
      builder: (context, setState) {
        final selectedPerNote = {
          for (final id in noteIds)
            id: {
              for (final t in store.tagsByNote[id] ?? const <TagRow>[]) t.id,
            },
        };
        final selectedPerVerse = {
          for (final id in verseIds)
            id: {
              for (final t in store.tagsByVerse[id] ?? const <TagRow>[]) t.id,
            },
        };
        bool selectedEverywhere(int tagId) =>
            total > 0 &&
            selectedPerNote.values.every((ids) => ids.contains(tagId)) &&
            selectedPerVerse.values.every((ids) => ids.contains(tagId));
        Future<void> toggle(int tagId) async {
          for (final entry in selectedPerNote.entries) {
            final next = {...entry.value};
            next.contains(tagId) ? next.remove(tagId) : next.add(tagId);
            await store.setTag(entry.key, next.toList());
          }
          for (final entry in selectedPerVerse.entries) {
            final next = {...entry.value};
            next.contains(tagId) ? next.remove(tagId) : next.add(tagId);
            await store.setVerseTags(entry.key, next.toList());
          }
        }

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in store.tags)
                      TagChip(
                        label: '#${t.name}',
                        selected: selectedEverywhere(t.id),
                        onTap: total == 0
                            ? null
                            : () async {
                                await toggle(t.id);
                                setState(() {});
                              },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: AppTokens.searchHeight,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space12,
                      ),
                      decoration: BoxDecoration(
                        color: AppTokens.surfaceOf(context),
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: AppTokens.borderOf(context)),
                      ),
                      child: TextField(
                        controller: controller,
                        cursorColor: AppTokens.primary,
                        style: AppText.body13.copyWith(
                          color: AppTokens.textOf(context),
                        ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: 'Tag baru',
                          hintStyle: AppText.body13.copyWith(
                            color: AppTokens.textFaint,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space8),
                  AppButton(
                    label: 'Buat',
                    height: AppTokens.searchHeight,
                    onPressed: () async {
                      final name = controller.text.trim();
                      if (name.isEmpty) return;
                      final id = await store.createTag(name);
                      for (final noteId in noteIds) {
                        final next = {
                          for (final t
                              in store.tagsByNote[noteId] ?? const <TagRow>[])
                            t.id,
                          id,
                        };
                        await store.setTag(noteId, next.toList());
                      }
                      for (final verseId in verseIds) {
                        final next = {
                          for (final t
                              in store.tagsByVerse[verseId] ??
                                  const <TagRow>[])
                            t.id,
                          id,
                        };
                        await store.setVerseTags(verseId, next.toList());
                      }
                      controller.clear();
                      setState(() {});
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}
