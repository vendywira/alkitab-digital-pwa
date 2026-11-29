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
    // just_audio_web 0.4.16 meng-cache pemutar playlist root (id `''`) dan
    // tidak memperbaruinya saat `setAudioSource` dipanggil lagi; akibatnya
    // sumber kedua memutar ulang sumber pertama. `stop()` menonaktifkan
    // platform lama sehingga cache dibangun ulang untuk URL baru.
    // ponytail: workaround plugin; hapus bila just_audio_web memperbaikinya.
    if (player.audioSource != null) {
      try {
        await player.stop();
      } catch (_) {}
    }
    return player
        .setAudioSource(AudioSource.uri(Uri.parse(url)))
        .timeout(const Duration(seconds: 5), onTimeout: () => null);
  }

  /// Putar mulai dari [position].
  ///
  /// just_audio web mengunci `processingState` di `completed` setelah audio
  /// habis. `positionStream` hanya maju saat state `ready`, jadi setelah
  /// replay timeline bisa beku walau suara berbunyi. `load()` memaksa
  /// transisi ke `ready`, lalu posisi diterapkan ulang.
  Future<void> playFrom(Duration position) async {
    if (player.processingState == ProcessingState.completed) {
      try {
        await player.pause();
        await player.load();
      } catch (_) {}
    }
    await player.seek(position);
    // `play()` sengaja tidak ditunggu: future-nya baru selesai saat berhenti.
    unawaited(player.play());
  }

  /// Putar ulang dari awal, termasuk setelah pemutaran selesai.
  Future<void> replay() => playFrom(Duration.zero);

  /// Putar media yang sudah tersimpan (blob URL web / file URI mobile).
  Future<void> playUrl(String url) async {
    await loadUrl(url);
    await player.play();
  }

  Future<void> resume() => player.play();

  Future<void> pause() => player.pause();

  Future<void> seek(Duration position) => player.seek(position);

  Future<void> setSpeed(double speed) => player.setSpeed(speed);

  Future<void> dispose() => player.dispose();
}
