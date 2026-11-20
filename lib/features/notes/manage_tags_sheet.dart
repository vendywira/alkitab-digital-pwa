import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Kelola Tag. Bila `noteIds` diberikan, tag berlaku untuk item itu.
Future<void> showManageTagsSheet(
  BuildContext context, {
  List<int> noteIds = const [],
}) {
  final store = AppScope.of(context).highlights;
  final controller = TextEditingController();

  return showAppSheet<void>(
    context,
    title: 'Kelola Tag',
    subtitle: noteIds.isEmpty
        ? 'Tag tersimpan di perangkat.'
        : 'Berlaku untuk ${noteIds.length} catatan.',
    child: StatefulBuilder(
      builder: (context, setState) {
        final selectedPerNote = {
          for (final id in noteIds)
            id: {
              for (final t in store.tagsByNote[id] ?? const <TagRow>[]) t.id,
            },
        };
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space8,
                children: [
                  for (final t in store.tags)
                    FilterPill(
                      label: '#${t.name}',
                      selected:
                          noteIds.isNotEmpty &&
                          selectedPerNote.values.every(
                            (ids) => ids.contains(t.id),
                          ),
                      onTap: noteIds.isEmpty
                          ? null
                          : () async {
                              for (final entry in selectedPerNote.entries) {
                                final next = {...entry.value};
                                next.contains(t.id)
                                    ? next.remove(t.id)
                                    : next.add(t.id);
                                await store.setTag(entry.key, next.toList());
                              }
                              setState(() {});
                            },
                    ),
                ],
              ),
              const SizedBox(height: AppTokens.space16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: AppTokens.searchHeight,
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
