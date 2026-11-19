import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'storage_factory.dart';

/// Media selalu dari bytes lokal → Blob URL / file URI, tanpa streaming.
class AudioService {
  AudioService(this.storage);

  final StorageService storage;
  late final AudioPlayer player = AudioPlayer();

  Future<void> playAsset(
    String asset, {
    String key = 'demo.wav',
    String mime = 'audio/wav',
  }) async {
    final data = await rootBundle.load(asset);
    await storage.saveFile(key, data.buffer.asUint8List());
    final url = await storage.getMediaUrl(key, mime: mime);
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
