import 'package:flutter/material.dart';

import '../../shared/widgets/sheet.dart';
import '../../app/theme/tokens.dart';

/// Sheet Sumber Foto (mockup): Kamera / Galeri.
Future<String?> showPhotoSource(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: 'Sumber Foto',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetAction(
          icon: Icons.photo_camera_outlined,
          label: 'Kamera',
          onTap: () => Navigator.of(context).pop('camera'),
        ),
        SheetAction(
          icon: Icons.photo_library_outlined,
          label: 'Galeri',
          onTap: () => Navigator.of(context).pop('gallery'),
        ),
      ],
    ),
  );
}

/// Sheet Sumber Video (mockup): Rekam video / Batal.
Future<String?> showVideoSource(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: 'Sumber Video',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetAction(
          icon: Icons.videocam_outlined,
          label: 'Rekam video',
          onTap: () => Navigator.of(context).pop('record'),
        ),
        SheetAction(
          icon: Icons.close,
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

/// Kartu lampiran yang dipakai editor catatan.
Widget attachmentTile(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String subtitle,
}) {
  return ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: AppTokens.primary),
    title: Text(title, style: AppText.body),
    subtitle: Text(subtitle, style: AppText.meta.copyWith(fontSize: 10)),
  );
}
