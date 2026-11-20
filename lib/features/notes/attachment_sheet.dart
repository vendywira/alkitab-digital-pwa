import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../core/services/captured_media.dart';
import '../../core/services/media_capture.dart';
import '../../core/services/media_picker.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';
import 'media_source_sheets.dart';
import 'recorder_dialog.dart';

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

/// Ambil media nyata dari perangkat, simpan byte-nya, lalu kembalikan baris
/// lampiran. `null` berarti pengguna membatalkan atau perangkat menolak.
Future<AttachmentsCompanion?> showAttachmentSheet(
  BuildContext context,
  String kind,
) async {
  final scope = AppScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  CapturedMedia? media;

  switch (kind) {
    case 'voice':
      media = await _record(context, kind: MediaKind.voice);
    case 'photo':
      final source = await showPhotoSource(context);
      if (source == null) return null;
      media = source == 'camera'
          ? await takePhoto()
          : await pickMediaFile(kind: MediaKind.photo);
      if (media == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Foto tidak diambil. Cek izin kamera/galeri.'),
          ),
        );
        return null;
      }
    default:
      if (!context.mounted) return null;
      final source = await showVideoSource(context);
      if (source == null || !context.mounted) return null;
      media = source == 'gallery'
          ? await pickMediaFile(kind: MediaKind.video)
          : await _record(context, kind: MediaKind.video);
      if (media == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Video tidak dipilih. Cek izin kamera/galeri.'),
          ),
        );
        return null;
      }
  }

  if (media == null) return null;
  final key = 'attach_${DateTime.now().microsecondsSinceEpoch}_${media.name}';
  await scope.storage.saveFile(key, media.bytes);
  return AttachmentsCompanion.insert(
    noteId: 0,
    kind: kind,
    storageKey: key,
    bytesSize: Value(media.bytes.length),
    durationMs: Value(media.durationMs ?? 0),
  );
}

Future<CapturedMedia?> _record(
  BuildContext context, {
  required MediaKind kind,
}) {
  return showDialog<CapturedMedia?>(
    context: context,
    barrierDismissible: false,
    builder: (_) => RecorderDialog(video: kind == MediaKind.video),
  );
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
