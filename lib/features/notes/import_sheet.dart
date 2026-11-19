import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/file_download.dart';
import '../../core/services/package_service.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Impor: pilih ZIP, lalu tulis ke `user_data.db`.
Future<void> showImportSheet(BuildContext context) {
  final scope = AppScope.of(context);
  final package = PackageService(scope.highlights.db);
  var busy = false;

  return showAppSheet<void>(
    context,
    title: 'Impor Catatan',
    child: StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppTokens.space12),
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Row(
                children: [
                  const IconBadge(icon: Icons.unarchive_outlined),
                  const SizedBox(width: AppTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'alkitab-catatan.zip',
                          style: AppText.body13.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppTokens.primary,
                          ),
                        ),
                        const SizedBox(height: AppTokens.space2),
                        Text(
                          'catatan.json + media',
                          style: AppText.meta11.copyWith(
                            color: AppTokens.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            for (final line in const [
              'Catatan baru ditambahkan',
              'Catatan yang sama dilewati',
              'Media dipulihkan bila ada',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: AppTokens.success,
                    ),
                    const SizedBox(width: AppTokens.space8),
                    Text(
                      line,
                      style: AppText.meta11.copyWith(
                        color: AppTokens.textOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppTokens.space12),
            AppButton(
              label: busy ? 'Mengimpor…' : 'Pilih file ZIP',
              icon: Icons.file_open_outlined,
              busy: busy,
              onPressed: () async {
                final bytes = await pickFileBytes(accept: '.zip');
                if (bytes == null) return;
                setState(() => busy = true);
                final count = await package.importPackageBytes(bytes);
                await scope.highlights.load();
                if (!context.mounted) return;
                setState(() => busy = false);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$count catatan diimpor')),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
