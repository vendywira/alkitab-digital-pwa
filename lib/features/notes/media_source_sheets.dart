import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Sumber Foto (mockup 23): Kamera / Galeri.
Future<String?> showPhotoSource(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: 'Sumber Foto',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetRow(
          icon: Icons.photo_camera_outlined,
          label: 'Kamera',
          sub: 'Ambil foto baru',
          onTap: () => Navigator.of(context).pop('camera'),
        ),
        const SizedBox(height: AppTokens.space8),
        SheetRow(
          icon: Icons.photo_library_outlined,
          label: 'Galeri',
          sub: 'Pilih dari perangkat',
          onTap: () => Navigator.of(context).pop('gallery'),
        ),
      ],
    ),
  );
}

/// Sheet Sumber Rekaman Suara: Rekam langsung / Pilih file audio / Batal.
Future<String?> showVoiceSource(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: 'Sumber Rekaman Suara',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetRow(
          icon: Icons.mic_none,
          label: 'Rekam suara',
          sub: 'Rekam langsung di aplikasi',
          onTap: () => Navigator.of(context).pop('record'),
        ),
        const SizedBox(height: AppTokens.space8),
        SheetRow(
          icon: Icons.audio_file_outlined,
          label: 'Pilih file audio',
          sub: 'MP3, M4A/MP4, WAV, OGG dari perangkat',
          onTap: () => Navigator.of(context).pop('file'),
        ),
        const SizedBox(height: AppTokens.space8),
        SheetRow(
          icon: Icons.close,
          label: 'Batal',
          trailing: false,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

/// Sheet Sumber Video (mockup 24): Rekam video / Galeri / Batal.
Future<String?> showVideoSource(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: 'Sumber Video',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetRow(
          icon: Icons.videocam_outlined,
          label: 'Rekam video',
          sub: 'Buka kamera bawaan',
          onTap: () => Navigator.of(context).pop('record'),
        ),
        const SizedBox(height: AppTokens.space8),
        SheetRow(
          icon: Icons.video_library_outlined,
          label: 'Galeri',
          sub: 'Pilih video dari perangkat',
          onTap: () => Navigator.of(context).pop('gallery'),
        ),
        const SizedBox(height: AppTokens.space8),
        SheetRow(
          icon: Icons.close,
          label: 'Batal',
          trailing: false,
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
  return SheetRow(icon: icon, label: title, sub: subtitle, trailing: false);
}
