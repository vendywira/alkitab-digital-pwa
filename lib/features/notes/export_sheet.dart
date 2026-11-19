import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/file_download.dart';
import '../../core/services/package_service.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Ekspor: satu ZIP `alkitab-catatan.zip` berisi `catatan.json`.
Future<void> showExportSheet(BuildContext context, List<int> noteIds) {
  final scope = AppScope.of(context);
  final package = PackageService(scope.highlights.db);
  final media = noteIds.fold<int>(
    0,
    (sum, id) => sum + (scope.highlights.attachmentsByNote[id]?.length ?? 0),
  );
  var busy = false;

  return showAppSheet<void>(
    context,
    title: 'Ekspor Catatan',
    child: StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppTokens.space12),
              decoration: BoxDecoration(
                color: AppTokens.surfaceOf(context),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: AppTokens.borderOf(context)),
              ),
              child: Row(
                children: [
                  const IconBadge(icon: Icons.folder_zip_outlined),
                  const SizedBox(width: AppTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'alkitab-catatan.zip',
                          style: AppText.body13.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppTokens.textOf(context),
                          ),
                        ),
                        const SizedBox(height: AppTokens.space2),
                        Text(
                          '${noteIds.length} catatan · $media media',
                          style: AppText.meta11,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            Text(
              'Berisi catatan.json + $media media. Simpan file ini untuk '
              'memindahkan catatan ke perangkat lain.',
              style: AppText.meta11.copyWith(height: 1.5),
            ),
            const SizedBox(height: AppTokens.space16),
            AppButton(
              label: busy ? 'Menyiapkan…' : 'Ekspor ZIP',
              icon: Icons.archive_outlined,
              busy: busy,
              onPressed: () async {
                setState(() => busy = true);
                final bytes = await package.buildPackageBytes(noteIds);
                await saveBytesFile(
                  'alkitab-catatan.zip',
                  bytes,
                  mime: 'application/zip',
                );
                if (!context.mounted) return;
                setState(() => busy = false);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${noteIds.length} catatan diekspor '
                      '(${bytes.length} byte)',
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
