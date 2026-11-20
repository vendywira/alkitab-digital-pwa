import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/file_download.dart';
import '../../core/services/package_service.dart';
import '../../core/services/share_file.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

typedef SaveBytes =
    Future<void> Function(String name, Uint8List bytes, {String mime});
typedef ShareBytes =
    Future<bool> Function(
      String name,
      Uint8List bytes, {
      String mime,
      String? text,
    });

/// Sheet Ekspor: satu ZIP `alkitab-catatan.zip` berisi `catatan.json` + media.
/// [saveFile] dan [shareFile] bisa diganti di test.
Future<void> showExportSheet(
  BuildContext context,
  List<int> noteIds, {
  SaveBytes saveFile = saveBytesFile,
  ShareBytes shareFile = shareBytesFile,
}) {
  final scope = AppScope.of(context);
  final package = PackageService(scope.highlights.db, storage: scope.storage);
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
              'Berisi catatan.json + $media media. Unduh atau kirim ZIP ini '
              'lewat WhatsApp/aplikasi lain, lalu impor di perangkat mana pun.',
              style: AppText.meta11.copyWith(height: 1.5),
            ),
            const SizedBox(height: AppTokens.space16),
            AppButton(
              label: busy ? 'Menyiapkan…' : 'Bagikan ZIP',
              icon: Icons.share_outlined,
              busy: busy,
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                setState(() => busy = true);
                try {
                  final bytes = await package.buildPackageBytes(noteIds);
                  final shared = await shareFile(
                    'alkitab-catatan.zip',
                    bytes,
                    mime: 'application/zip',
                    text: '${noteIds.length} catatan Alkitab',
                  );
                  var message = 'ZIP siap dibagikan (${bytes.length} byte)';
                  if (!shared) {
                    // Browser tanpa Web Share API: pakai unduhan biasa.
                    await saveFile(
                      'alkitab-catatan.zip',
                      bytes,
                      mime: 'application/zip',
                    );
                    message =
                        'Berbagi tidak didukung; ZIP diunduh '
                        '(${bytes.length} byte)';
                  }
                  if (!context.mounted) return;
                  setState(() => busy = false);
                  Navigator.of(context).pop();
                  messenger.showSnackBar(SnackBar(content: Text(message)));
                } catch (e) {
                  if (!context.mounted) return;
                  setState(() => busy = false);
                  messenger.showSnackBar(
                    SnackBar(content: Text('Gagal mengekspor: $e')),
                  );
                }
              },
            ),
            if (kIsWeb) ...[
              const SizedBox(height: AppTokens.space8),
              AppButton(
                label: 'Unduh ZIP',
                icon: Icons.download_outlined,
                soft: true,
                busy: busy,
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  setState(() => busy = true);
                  try {
                    final bytes = await package.buildPackageBytes(noteIds);
                    await saveFile(
                      'alkitab-catatan.zip',
                      bytes,
                      mime: 'application/zip',
                    );
                    if (!context.mounted) return;
                    setState(() => busy = false);
                    Navigator.of(context).pop();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          '${noteIds.length} catatan diekspor '
                          '(${bytes.length} byte)',
                        ),
                      ),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    setState(() => busy = false);
                    messenger.showSnackBar(
                      SnackBar(content: Text('Gagal mengekspor: $e')),
                    );
                  }
                },
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
