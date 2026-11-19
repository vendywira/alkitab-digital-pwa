import 'dart:async';

import 'package:mobx/mobx.dart';

import '../../core/services/audio_service.dart';

part 'audio_store.g.dart';

class AudioStore = _AudioStore with _$AudioStore;

abstract class _AudioStore with Store {
  _AudioStore(this.service);

  /// Dipanggil setelah app jalan; tes tidak perlu plugin audio.
  void init() {
    _subs.add(service.player.positionStream.listen((p) {
      runInAction(() => position = p);
    }));
    _subs.add(service.player.durationStream.listen((d) {
      runInAction(() => duration = d ?? Duration.zero);
    }));
    _subs.add(service.player.playerStateStream.listen((s) {
      runInAction(() => playing = s.playing);
    }));
  }

  final AudioService service;
  final List<StreamSubscription<Object?>> _subs = [];

  @observable
  bool playing = false;

  @observable
  Duration position = Duration.zero;

  @observable
  Duration duration = const Duration(minutes: 8, seconds: 45);

  @observable
  double speed = 1;

  @observable
  String? error;

  @action
  Future<void> playChapter() async {
    error = null;
    try {
      await service.playAsset('assets/media/demo.wav');
    } catch (e) {
      error = 'Audio tidak bisa dimuat.';
    }
  }

  @action
  Future<void> toggle() => service.toggle();

  @action
  Future<void> seekBy(int seconds) async {
    final next = position + Duration(seconds: seconds);
    await service.seek(
      next < Duration.zero ? Duration.zero : next,
    );
  }

  @action
  Future<void> cycleSpeed() async {
    speed = speed == 1 ? 1.25 : speed == 1.25 ? 1.5 : 1;
    await service.setSpeed(speed);
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    service.dispose();
  }
}
