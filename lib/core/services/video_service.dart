import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

/// Video dari Blob URL (web) atau media lokal (mobile). Tidak ada streaming
/// paket yang sudah diunduh.
class VideoService {
  VideoPlayerController? controller;

  Future<bool> openBlob(String blobUrl) async {
    if (!kIsWeb || blobUrl.isEmpty) return false;
    controller = VideoPlayerController.networkUrl(Uri.parse(blobUrl));
    await controller!.initialize();
    return true;
  }

  Future<void> dispose() async {
    await controller?.dispose();
    controller = null;
  }
}
