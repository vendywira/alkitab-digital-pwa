import 'dart:async';

import 'package:just_audio/just_audio.dart' show ProcessingState;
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
        syncPlayerState(
          processingState: s.processingState,
          playing: s.playing,
          position: position,
          duration: duration,
        );
      }),
    );
  }

  /// Selaraskan state UI dari event pemutar.
  ///
  /// just_audio web mengunci `processingState` di `completed` setelah audio
  /// habis dan tidak kembali ke `ready` saat seek/play; `playing` juga tetap
  /// true. Karena itu "selesai" disimpulkan dari posisi, bukan status saja.
  /// Pemutar dinormalkan dengan `pause()` supaya `toggle()` berikutnya
  /// memutar, bukan menjeda.
  @action
  void syncPlayerState({
    required ProcessingState processingState,
    required bool playing,
    required Duration position,
    required Duration duration,
  }) {
    this.duration = duration;
    final ended =
        processingState == ProcessingState.completed &&
        (duration <= Duration.zero ||
            position >= duration - const Duration(milliseconds: 250));
    this.position = ended && duration > Duration.zero ? duration : position;
    completed = ended;
    this.playing = playing && !ended;
    if (ended && playing) unawaited(service.pause());
  }

  final AudioService service;
  final List<StreamSubscription<Object?>> _subs = [];

  @observable
  bool playing = false;

  /// Pemutaran sudah mencapai akhir; menekan putar harus mengulang dari awal.
  @observable
  bool completed = false;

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
  Future<void> loadKey(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async {
    error = null;
    if (currentKey == key) return;
    position = Duration.zero;
    this.duration = Duration.zero;
    completed = false;
    try {
      final url = await service.storage.getMediaUrl(
        key,
        mime: mime,
        duration: duration,
      );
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
  Future<void> playKey(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async {
    await loadKey(key, mime: mime, duration: duration);
    if (error != null || currentKey != key) return;
    // `play()` baru selesai saat audio berhenti; jangan tunggu.
    unawaited(service.resume());
  }

  /// Putar/jeda satu media; media lain otomatis diganti.
  @action
  Future<void> toggleKey(
    String key, {
    required String mime,
    Duration? duration,
  }) async {
    if (currentKey != key) {
      await loadKey(key, mime: mime, duration: duration);
      if (error != null || currentKey != key) return;
      unawaited(service.resume());
      return;
    }
    // WebM hasil rekaman tidak punya durasi, jadi akhir pemutaran hanya bisa
    // diketahui dari status pemutar, bukan dari `position >= duration`.
    if (completed ||
        (this.duration > Duration.zero && position >= this.duration)) {
      // Event state dari just_audio masih membawa processingState `completed`
      // sesaat setelah replay; posisi harus sudah 0 supaya tidak dianggap
      // selesai lagi dan langsung dijeda.
      completed = false;
      position = Duration.zero;
      await service.replay();
      return;
    }
    if (playing) {
      unawaited(service.pause());
    } else {
      unawaited(service.playFrom(position));
    }
  }

  @action
  Future<void> seekTo(Duration target) async {
    if (currentKey == null) return;
    final clamped = target < Duration.zero ? Duration.zero : target;
    // Seek berarti pengguna keluar dari kondisi selesai; tombol play harus
    // melanjutkan dari posisi ini, bukan replay dari awal.
    completed = false;
    position = clamped;
    await service.seek(clamped);
  }

  /// Audio pasal hanya ada bila paket audio diunduh lebih dulu.
  @action
  Future<void> playChapter({required int bookId, required int chapter}) =>
      playKey('audio_${bookId}_$chapter');

  @action
  Future<void> toggle() =>
      playing ? service.pause() : service.playFrom(position);

  @action
  Future<void> seekBy(int seconds) =>
      seekTo(position + Duration(seconds: seconds));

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
