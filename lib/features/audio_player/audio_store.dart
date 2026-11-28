import 'dart:async';

import 'package:mobx/mobx.dart';

import '../../core/services/audio_service.dart';

part 'audio_store.g.dart';

class AudioStore = _AudioStore with _$AudioStore;

abstract class _AudioStore with Store {
  _AudioStore(this.service);

  /// Dipanggil setelah app jalan; tes tidak perlu plugin audio.
  void init() {
    _subs.add(
      service.player.positionStream.listen((p) {
        runInAction(() => position = p);
      }),
    );
    _subs.add(
      service.player.durationStream.listen((d) {
        runInAction(() => duration = d ?? Duration.zero);
      }),
    );
    _subs.add(
      service.player.playerStateStream.listen((s) {
        runInAction(() => playing = s.playing);
      }),
    );
  }

  final AudioService service;
  final List<StreamSubscription<Object?>> _subs = [];

  @observable
  bool playing = false;

  @observable
  Duration position = Duration.zero;

  @observable
  Duration duration = Duration.zero;

  @observable
  double speed = 1;

  @observable
  String? error;

  /// Kunci media yang sedang dimuat, agar kartu lampiran tahu statusnya.
  @observable
  String? currentKey;

  /// Muat media tanpa memutar; dipakai saat pengguna menggeser timeline.
  /// Durasi asli baru terisi dari `durationStream` setelah ini selesai.
  @action
  Future<void> loadKey(String key, {String mime = 'audio/mpeg'}) async {
    error = null;
    if (currentKey == key) return;
    position = Duration.zero;
    duration = Duration.zero;
    try {
      final url = await service.storage.getMediaUrl(key, mime: mime);
      if (url.isEmpty) {
        error = 'Audio belum ada di perangkat ini.';
        return;
      }
      await service.loadUrl(url);
      currentKey = key;
    } catch (e) {
      error = 'Audio tidak bisa dimuat.';
    }
  }

  /// Putar audio dari storage lokal (paket audio pasal atau rekaman catatan).
  @action
  Future<void> playKey(String key, {String mime = 'audio/mpeg'}) async {
    await loadKey(key, mime: mime);
    if (error != null || currentKey != key) return;
    await service.resume();
  }

  /// Putar/jeda satu media; media lain otomatis diganti.
  @action
  Future<void> toggleKey(String key, {required String mime}) async {
    if (currentKey != key) {
      await loadKey(key, mime: mime);
      if (error != null || currentKey != key) return;
      await service.resume();
      return;
    }
    if (duration > Duration.zero && position >= duration) {
      await service.seek(Duration.zero);
    }
    await service.toggle();
  }

  @action
  Future<void> seekTo(Duration target) async {
    if (currentKey == null) return;
    await service.seek(target < Duration.zero ? Duration.zero : target);
  }

  /// Audio pasal hanya ada bila paket audio diunduh lebih dulu.
  @action
  Future<void> playChapter({required int bookId, required int chapter}) =>
      playKey('audio_${bookId}_$chapter');

  @action
  Future<void> toggle() => service.toggle();

  @action
  Future<void> seekBy(int seconds) async {
    final next = position + Duration(seconds: seconds);
    await service.seek(next < Duration.zero ? Duration.zero : next);
  }

  @action
  Future<void> cycleSpeed() async {
    speed = speed == 1
        ? 1.25
        : speed == 1.25
        ? 1.5
        : 1;
    await service.setSpeed(speed);
  }

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    service.dispose();
  }
}
