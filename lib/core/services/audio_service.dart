import 'package:just_audio/just_audio.dart';

import 'storage_factory.dart';

/// Media selalu dari bytes lokal → Blob URL / file URI, tanpa streaming.
class AudioService {
  AudioService(this.storage);

  final StorageService storage;
  late final AudioPlayer player = AudioPlayer();

  /// Putar media yang sudah tersimpan (blob URL web / file URI mobile).
  Future<void> playUrl(String url) async {
    if (url.isEmpty) throw StateError('media tidak ditemukan');
    await player.setAudioSource(AudioSource.uri(Uri.parse(url)));
    await player.play();
  }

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
