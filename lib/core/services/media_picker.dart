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

const _audioExtensions = [
  'mp3',
  'm4a',
  'mp4',
  'm4v',
  'aac',
  'wav',
  'ogg',
  'oga',
  'opus',
  'webm',
];

/// Pilih satu foto/video/audio dari penyimpanan perangkat.
Future<CapturedMedia?> pickMediaFile({required MediaKind kind}) async {
  final result = await FilePicker.platform.pickFiles(
    type: kind == MediaKind.voice
        ? FileType.custom
        : kind == MediaKind.video
        ? FileType.video
        : FileType.image,
    allowedExtensions: kind == MediaKind.voice ? _audioExtensions : null,
    withData: true,
  );
  final file = result?.files.single;
  final bytes = file?.bytes;
  if (file == null || bytes == null || bytes.isEmpty) return null;

  final extension = (file.extension ?? '').toLowerCase().replaceFirst('.', '');
  final mime = _mimeFor(kind, extension);
  return CapturedMedia(bytes: bytes, name: file.name, mime: mime);
}

String _mimeFor(MediaKind kind, String extension) {
  if (kind == MediaKind.voice) {
    return switch (extension) {
      'mp3' => 'audio/mpeg',
      'm4a' || 'mp4' || 'm4v' => 'audio/mp4',
      'aac' => 'audio/aac',
      'wav' => 'audio/wav',
      'ogg' || 'oga' || 'opus' => 'audio/ogg',
      'webm' => 'audio/webm',
      _ => 'audio/mpeg',
    };
  }
  return _mimeByExtension[extension] ??
      (kind == MediaKind.video ? 'video/mp4' : 'image/jpeg');
}
