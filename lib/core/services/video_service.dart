import 'package:video_player/video_player.dart';

import 'video_controller.dart';

/// Video dari Blob URL (web) atau file lokal (mobile). Tidak ada streaming
/// paket yang sudah diunduh.
class VideoService {
  VideoPlayerController? controller;

  Future<bool> open(String url) async {
    if (url.isEmpty) return false;
    final previous = controller;
    controller = null;
    await previous?.dispose();
    final next = createVideoController(url);
    controller = next;
    try {
      await next.initialize();
      return true;
    } catch (_) {
      await next.dispose();
      controller = null;
      rethrow;
    }
  }

  Future<void> dispose() async {
    final current = controller;
    controller = null;
    await current?.dispose();
  }
}
