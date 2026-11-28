import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'storage_factory.dart';

/// Media selalu dari bytes lokal → Blob URL / file URI, tanpa streaming.
class AudioService {
  AudioService(this.storage);

  final StorageService storage;
  late final AudioPlayer player = AudioPlayer();

  /// Muat media tanpa memutar, supaya durasi asli diketahui lebih dulu.
  ///
  /// WebM hasil rekaman kadang tidak pernah memicu `durationchange`, sehingga
  /// `setAudioSource` menggantung. Jangan blokir pemutaran karenanya.
  Future<Duration?> loadUrl(String url) async {
    if (url.isEmpty) throw StateError('media tidak ditemukan');
    return player
        .setAudioSource(AudioSource.uri(Uri.parse(url)))
        .timeout(const Duration(seconds: 5), onTimeout: () => null);
  }

  /// Putar ulang dari awal, termasuk setelah pemutaran selesai. `play()`
  /// sengaja tidak ditunggu: future-nya baru selesai saat audio berhenti.
  Future<void> replay() async {
    await player.pause();
    await player.seek(Duration.zero);
    unawaited(player.play());
  }

  /// Putar media yang sudah tersimpan (blob URL web / file URI mobile).
  Future<void> playUrl(String url) async {
    await loadUrl(url);
    await player.play();
  }

  Future<void> resume() => player.play();

  Future<void> toggle() async {
    if (player.playing) {
      await player.pause();
    } else {
      await player.play();
    }
  }

  Future<void> seek(Duration position) => player.seek(position);

  Future<void> setSpeed(double speed) => player.setSpeed(speed);

  Future<void> dispose() => player.dispose();
}
