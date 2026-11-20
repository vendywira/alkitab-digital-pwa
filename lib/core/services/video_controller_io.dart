import 'dart:io';

import 'package:video_player/video_player.dart';

/// Sumber video dari URL media (web: Blob URL, mobile: file://).
VideoPlayerController createVideoController(String url) {
  final uri = Uri.parse(url);
  if (uri.isScheme('file')) {
    return VideoPlayerController.file(File.fromUri(uri));
  }
  return VideoPlayerController.networkUrl(uri);
}
