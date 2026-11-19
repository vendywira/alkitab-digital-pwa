import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';
import 'media_source_sheets.dart';

/// Pilih jenis lampiran dulu (mockup: suara · foto · video).
Future<String?> showAttachmentKind(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: 'Tambah Lampiran',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetAction(
          icon: Icons.mic_none,
          label: 'Rekaman suara',
          onTap: () => Navigator.of(context).pop('voice'),
        ),
        const SizedBox(height: AppTokens.space8),
        SheetAction(
          icon: Icons.image_outlined,
          label: 'Foto',
          onTap: () => Navigator.of(context).pop('photo'),
        ),
        const SizedBox(height: AppTokens.space8),
        SheetAction(
          icon: Icons.videocam_outlined,
          label: 'Video',
          onTap: () => Navigator.of(context).pop('video'),
        ),
      ],
    ),
  );
}

/// Tambah lampiran demo: voice menyimpan `demo.wav` ke storage lokal.
Future<AttachmentsCompanion?> showAttachmentSheet(
  BuildContext context,
  String kind,
) async {
  final scope = AppScope.of(context);

  switch (kind) {
    case 'voice':
      final data = await rootBundle.load('assets/media/demo.wav');
      await scope.storage.saveFile('demo.wav', data.buffer.asUint8List());
      return AttachmentsCompanion.insert(
        noteId: 0,
        kind: 'voice',
        storageKey: 'demo.wav',
        bytesSize: Value(data.lengthInBytes),
        durationMs: const Value(3000),
      );

    case 'photo':
      final source = await showPhotoSource(context);
      if (source == null) return null;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Kamera/galeri belum tersedia di demo ($source)'),
          ),
        );
      }
      return AttachmentsCompanion.insert(
        noteId: 0,
        kind: 'photo',
        storageKey: 'Gambar: langit pagi hari pertama',
      );

    default:
      final source = await showVideoSource(context);
      if (source == null) return null;
      return AttachmentsCompanion.insert(
        noteId: 0,
        kind: 'video',
        storageKey: 'Video: perenungan 1 menit',
        durationMs: const Value(72000),
      );
  }
}

/// Sheet Lampiran (mockup 10): daftar media catatan.
Future<void> showAttachmentsSheet(
  BuildContext context, {
  required List<AttachmentsCompanion> items,
}) {
  return showAppSheet<void>(
    context,
    title: 'Lampiran',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final a in items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.space8),
            child: SheetRow(
              icon: switch (a.kind.value) {
                'voice' => Icons.mic_none,
                'video' => Icons.videocam_outlined,
                _ => Icons.image_outlined,
              },
              label: switch (a.kind.value) {
                'voice' => 'Rekaman suara',
                'video' => 'Video',
                _ => 'Foto',
              },
              sub: a.storageKey.value,
              trailing: false,
            ),
          ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Text('Belum ada lampiran.', style: AppText.meta11),
          ),
      ],
    ),
  );
}
