import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Terjemahan (mockup 6): kode bulat, status, Unduh, toggle.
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
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.space8),
            child: GestureDetector(
              onTap: () async {
                if (item.status == 'Tersedia offline') {
                  await settings.setTranslation(item.id);
                  if (context.mounted) Navigator.of(context).pop();
                  return;
                }
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${item.id} belum terunduh.')),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                ),
                constraints: const BoxConstraints(minHeight: 62),
                decoration: BoxDecoration(
                  color: AppTokens.surfaceOf(context),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(
                    color: settings.translation == item.id
                        ? AppTokens.primary
                        : AppTokens.borderOf(context),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTokens.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        item.id,
                        style: AppText.buttonSm.copyWith(
                          fontSize: AppTokens.fs10,
                          color: AppTokens.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTokens.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.name,
                            style: AppText.body13.copyWith(
                              color: AppTokens.textOf(context),
                            ),
                          ),
                          const SizedBox(height: AppTokens.space2),
                          Text(
                            item.status,
                            style: AppText.meta11.copyWith(
                              color: item.status == 'Tersedia offline'
                                  ? AppTokens.success
                                  : AppTokens.textSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (settings.translation == item.id)
                      const Icon(
                        Icons.check_circle,
                        size: 20,
                        color: AppTokens.primary,
                      )
                    else if (item.status.startsWith('Unduh'))
                      Container(
                        height: 27,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space10,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppTokens.primarySoft,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                        ),
                        child: Text(
                          'Unduh',
                          style: AppText.buttonSm.copyWith(
                            color: AppTokens.primary,
                          ),
                        ),
                      )
                    else
                      Text(
                        '45%',
                        style: AppText.meta11.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppTokens.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
