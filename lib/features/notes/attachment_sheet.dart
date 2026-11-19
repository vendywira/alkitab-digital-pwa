import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/sheet.dart';
import 'media_source_sheets.dart';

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
        storageKey: 'demo-poster',
      );

    default:
      final source = await showVideoSource(context);
      if (source == null) return null;
      return AttachmentsCompanion.insert(
        noteId: 0,
        kind: 'video',
        storageKey: 'demo-poster',
      );
  }
}

/// Sheet Lampiran (mockup): daftar media catatan.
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
          attachmentTile(
            context,
            icon: a.kind.value == 'voice'
                ? Icons.mic_none
                : a.kind.value == 'video'
                    ? Icons.videocam_outlined
                    : Icons.image_outlined,
            title: switch (a.kind.value) {
              'voice' => 'Rekaman suara',
              'video' => 'Video',
              _ => 'Foto',
            },
            subtitle: a.storageKey.value,
          ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Text('Belum ada lampiran.', style: AppText.meta),
          ),
      ],
    ),
  );
}
