import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/sheet.dart';
import '../../shared/widgets/tag_chip.dart';

/// Sheet pilih/buat satu tag.
Future<TagRow?> showTagSheet(BuildContext context) async {
  final scope = AppScope.of(context);
  final controller = TextEditingController();
  return showAppSheet<TagRow>(
    context,
    title: 'Pilih Tag',
    child: StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppTokens.space6,
              runSpacing: AppTokens.space6,
              children: [
                for (final t in scope.highlights.tags)
                  TagChip(
                    label: t.name,
                    onTap: () => Navigator.of(context).pop(t),
                  ),
              ],
            ),
            const SizedBox(height: AppTokens.space12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    onSubmitted: (v) async {
                      if (v.trim().isEmpty) return;
                      final id = await scope.highlights.createTag(v.trim());
                      final tag = scope.highlights.tags
                          .where((t) => t.id == id)
                          .firstOrNull;
                      if (context.mounted && tag != null) {
                        Navigator.of(context).pop(tag);
                      }
                    },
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
                    final id = await scope.highlights.createTag(name);
                    final tag = scope.highlights.tags
                        .where((t) => t.id == id)
                        .firstOrNull;
                    if (context.mounted && tag != null) {
                      Navigator.of(context).pop(tag);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
