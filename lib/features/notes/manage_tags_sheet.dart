import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/tag_chip.dart';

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
    child: StatefulBuilder(
      builder: (context, setState) {
        final selectedPerNote = {
          for (final id in noteIds)
            id: {for (final t in store.tagsByNote[id] ?? const <TagRow>[]) t.id},
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (noteIds.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space8),
                child: Text(
                  'Berlaku untuk ${noteIds.length} item',
                  style: AppText.meta,
                ),
              ),
            Wrap(
              spacing: AppTokens.space6,
              runSpacing: AppTokens.space6,
              children: [
                for (final t in store.tags)
                  TagChip(
                    label: t.name,
                    selected: noteIds.isNotEmpty &&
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
            const SizedBox(height: AppTokens.space12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: const InputDecoration(
                      hintText: 'Tag baru',
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () async {
                    final name = controller.text.trim();
                    if (name.isEmpty) return;
                    await store.createTag(name);
                    controller.clear();
                    setState(() {});
                  },
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}
