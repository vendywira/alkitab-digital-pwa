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

  @action
  Future<void> open(String blobUrl) async {
    ready = false;
    error = null;
    try {
      ready = await service.openBlob(blobUrl);
      controller = service.controller;
      if (!ready) error = 'Video demo belum tersedia di perangkat ini.';
    } catch (e) {
      error = 'Video tidak bisa dibuka.';
    }
  }

  @action
  Future<void> togglePlay() async {
    final c = service.controller;
    if (c == null || !c.value.isInitialized) return;
    c.value.isPlaying ? await c.pause() : await c.play();
  }
}
