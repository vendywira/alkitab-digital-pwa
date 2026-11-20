import 'package:mobx/mobx.dart';
import 'package:video_player/video_player.dart';

import '../../core/services/video_service.dart';

part 'video_store.g.dart';

class VideoStore = _VideoStore with _$VideoStore;

abstract class _VideoStore with Store {
  _VideoStore(this.service);

  final VideoService service;

  @observable
  bool ready = false;

  @observable
  String? error;

  @observable
  VideoPlayerController? controller;

  @observable
  double speed = 1;

  /// Kecepatan yang diputar berurutan.
  static const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @action
  Future<void> open(String url) async {
    ready = false;
    error = null;
    speed = 1;
    try {
      ready = await service.open(url);
      controller = service.controller;
      if (!ready) error = 'Video tidak bisa dibuka di perangkat ini.';
    } catch (_) {
      ready = false;
      controller = null;
      error =
          'Video tidak bisa dibuka. Format mungkin tidak didukung browser.';
    }
  }

  @action
  void fail(String message) {
    ready = false;
    controller = null;
    error = message;
  }

  @action
  Future<void> togglePlay() async {
    final c = controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      if (c.value.position >= c.value.duration) {
        await c.seekTo(Duration.zero);
      }
      await c.play();
    }
  }

  @action
  Future<void> seekTo(Duration position) async {
    final c = controller;
    if (c == null || !c.value.isInitialized) return;
    await c.seekTo(position);
  }

  @action
  Future<void> setSpeed(double value) async {
    final c = controller;
    speed = value;
    if (c == null || !c.value.isInitialized) return;
    await c.setPlaybackSpeed(value);
  }

  @action
  Future<void> cycleSpeed() async {
    final index = speeds.indexOf(speed);
    await setSpeed(speeds[(index + 1) % speeds.length]);
  }

  @action
  Future<void> close() async {
    ready = false;
    controller = null;
    await service.dispose();
  }
}
