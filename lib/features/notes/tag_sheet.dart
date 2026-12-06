import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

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
              spacing: AppTokens.space8,
              runSpacing: AppTokens.space8,
              children: [
                for (final t in scope.highlights.tags)
                  FilterPill(
                    label: '#${t.name}',
                    onTap: () => Navigator.of(context).pop(t),
                  ),
              ],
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
                      autofocus: true,
                      cursorColor: AppTokens.primary,
                      style: AppText.body13.copyWith(
                        color: AppTokens.textOf(context),
                      ),
                      onSubmitted: (v) => _create(context, v, controller),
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
                  onPressed: () =>
                      _create(context, controller.text, controller),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _create(
  BuildContext context,
  String raw,
  TextEditingController controller,
) async {
  final name = raw.trim();
  if (name.isEmpty) return;
  final store = AppScope.of(context).highlights;
  final id = await store.createTag(name);
  final tag = store.tags.where((t) => t.id == id).firstOrNull;
  if (context.mounted && tag != null) {
    Navigator.of(context).pop(tag);
  }
}
