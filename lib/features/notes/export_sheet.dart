import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/file_download.dart';
import '../../core/services/package_service.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Ekspor: satu ZIP `alkitab-catatan.zip` berisi `catatan.json`.
Future<void> showExportSheet(BuildContext context, List<int> noteIds) {
  final scope = AppScope.of(context);
  final package = PackageService(scope.highlights.db);
  var busy = false;

  return showAppSheet<void>(
    context,
    title: 'Ekspor Catatan',
    child: StatefulBuilder(
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${noteIds.length} catatan · ZIP · catatan.json',
            style: AppText.meta,
          ),
          const SizedBox(height: AppTokens.space12),
          FilledButton.icon(
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    final bytes = await package.buildPackageBytes(noteIds);
                    await saveBytesFile(
                      'alkitab-catatan.zip',
                      bytes,
                      mime: 'application/zip',
                    );
                    if (context.mounted) {
                      setState(() => busy = false);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${noteIds.length} catatan diekspor (${bytes.length} byte)',
                          ),
                        ),
                      );
                    }
                  },
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.primary,
              minimumSize: const Size.fromHeight(46),
            ),
            icon: const Icon(Icons.archive_outlined, size: 18),
            label: Text(busy ? 'Menyiapkan…' : 'Ekspor ZIP'),
          ),
        ],
      ),
    ),
  );
}
