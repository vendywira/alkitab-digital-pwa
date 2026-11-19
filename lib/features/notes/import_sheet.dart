import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/file_download.dart';
import '../../core/services/package_service.dart';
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
      builder: (context, setState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Paket ZIP berisi catatan.json. Catatan yang sama dilewati.',
            style: AppText.meta.copyWith(height: 1.4),
          ),
          const SizedBox(height: AppTokens.space12),
          FilledButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final bytes = await pickFileBytes(accept: '.zip');
                    if (bytes == null) return;
                    setState(() => busy = true);
                    final count = await package.importPackageBytes(bytes);
                    await scope.highlights.load();
                    if (context.mounted) {
                      setState(() => busy = false);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('$count catatan diimpor')),
                      );
                    }
                  },
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.primary,
              minimumSize: const Size.fromHeight(46),
            ),
            icon: const Icon(Icons.unarchive_outlined, size: 18),
            label: Text(busy ? 'Mengimpor…' : 'Pilih file ZIP'),
          ),
        ],
      ),
    ),
  );
}
