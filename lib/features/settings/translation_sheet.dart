import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

/// Daftar terjemahan: TB tersedia, BIS/NKJV butuh unduh, TSI dalam proses.
Future<void> showTranslationSheet(BuildContext context) {
  final settings = AppScope.of(context).settings;
  const items = [
    (id: 'TB', name: 'Terjemahan Baru', status: 'Tersedia offline'),
    (id: 'BIS', name: 'Bahasa Indonesia Sehari-hari', status: 'Unduh · 11 MB'),
    (id: 'NKJV', name: 'New King James Version', status: 'Unduh · 14 MB'),
    (id: 'TSI', name: 'Terjemahan Sederhana Indonesia', status: '45%'),
  ];

  return showAppSheet<void>(
    context,
    title: 'Terjemahan',
    child: RadioGroup<String>(
      groupValue: settings.translation,
      onChanged: (v) async {
        if (v == null || v == 'TB') {
          if (v != null) await settings.setTranslation(v);
          if (context.mounted) Navigator.of(context).pop();
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$v belum terunduh.')),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Radio<String>(value: item.id),
              title: Text(item.name, style: AppText.body),
              subtitle: Text('${item.id} · ${item.status}', style: AppText.meta),
              trailing: item.status == 'Tersedia offline'
                  ? const Icon(Icons.check, size: 18, color: AppTokens.primary)
                  : const Icon(Icons.download_outlined, size: 18),
            ),
        ],
      ),
    ),
  );
}
