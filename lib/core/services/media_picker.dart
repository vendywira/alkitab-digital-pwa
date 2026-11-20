import 'package:file_picker/file_picker.dart';

import 'captured_media.dart';

const _mimeByExtension = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'gif': 'image/gif',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  'm4v': 'video/x-m4v',
};

/// Pilih satu foto/video dari galeri perangkat (web: pemilih file browser).
Future<CapturedMedia?> pickMediaFile({required MediaKind kind}) async {
  final result = await FilePicker.platform.pickFiles(
    type: kind == MediaKind.video ? FileType.video : FileType.image,
    withData: true,
  );
  final file = result?.files.single;
  final bytes = file?.bytes;
  if (file == null || bytes == null || bytes.isEmpty) return null;

  final extension = (file.extension ?? '').toLowerCase().replaceFirst('.', '');
  final mime =
      _mimeByExtension[extension] ??
      (kind == MediaKind.video ? 'video/mp4' : 'image/jpeg');
  return CapturedMedia(bytes: bytes, name: file.name, mime: mime);
}
