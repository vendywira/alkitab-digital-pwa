import 'dart:typed_data';

import 'package:alkitab_pwa/core/services/audio_service.dart';
import 'package:alkitab_pwa/features/audio_player/audio_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:mobx/mobx.dart' show runInAction;

import 'harness.dart' show MemoryStorage;

/// Menghindari plugin audio sungguhan; hanya mencatat perintah yang dikirim.
class _FakeAudioService extends AudioService {
  _FakeAudioService() : super(MemoryStorage());

  final calls = <String>[];
  final loadedUrls = <String>[];

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> playFrom(Duration position) async => calls.add('playFrom');

  @override
  Future<void> replay() async => calls.add('replay');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> seek(Duration position) async => calls.add('seek');

  @override
  Future<Duration?> loadUrl(String url) async {
    loadedUrls.add(url);
    return null;
  }
}

void main() {
  test('audio selesai: putar mengulang dari awal, bukan menjeda', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    runInAction(() {
      store.currentKey = 'note.webm';
      store.completed = true;
    });

    await store.toggleKey('note.webm', mime: 'audio/webm');

    expect(service.calls, ['replay']);
    expect(store.completed, isFalse);
    expect(store.position, Duration.zero);
  });

  test('durasi tidak diketahui dan belum selesai: tetap jeda/putar', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    runInAction(() => store.currentKey = 'note.webm');

    await store.toggleKey('note.webm', mime: 'audio/webm');

    expect(service.calls, ['playFrom']);
  });

  test('selesai: state pemutar tidak boleh mengunci tombol play', () {
    final service = _FakeAudioService();
    final store = AudioStore(service);

    // just_audio web: di akhir `playing` tetap true dan processingState
    // `completed` bertahan. Store harus menyimpulkan selesai dari posisi.
    store.syncPlayerState(
      processingState: ProcessingState.completed,
      playing: true,
      position: const Duration(seconds: 10),
      duration: const Duration(seconds: 10),
    );

    expect(store.completed, isTrue);
    expect(store.playing, isFalse);
    expect(service.calls, ['pause']);

    // Pengguna seek ke tengah, lalu pemutar melapor playing lagi dengan
    // processingState yang masih `completed` (perilaku web).
    store.syncPlayerState(
      processingState: ProcessingState.completed,
      playing: true,
      position: const Duration(seconds: 4),
      duration: const Duration(seconds: 10),
    );

    expect(store.completed, isFalse);
    expect(store.playing, isTrue);
  });

  test('seek membatalkan status selesai dan menggeser posisi', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    runInAction(() {
      store.currentKey = 'note.mp3';
      store.completed = true;
      store.duration = const Duration(seconds: 10);
      store.position = const Duration(seconds: 10);
    });

    await store.seekTo(const Duration(seconds: 4));

    expect(store.completed, isFalse);
    expect(store.position, const Duration(seconds: 4));
    expect(service.calls, ['seek']);

    // Tekan play berikutnya harus melanjutkan dari 4 detik, bukan replay.
    await store.toggleKey('note.mp3', mime: 'audio/mpeg');
    expect(service.calls, ['seek', 'playFrom']);
  });

  test('ganti rekaman memuat URL rekaman yang dipilih', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    await service.storage.saveFile('attach_a.mp3', Uint8List(1));
    await service.storage.saveFile('attach_b.mp3', Uint8List(1));
    runInAction(() => store.currentKey = 'attach_a.mp3');

    await store.toggleKey('attach_b.mp3', mime: 'audio/mpeg');

    expect(service.loadedUrls, ['blob:demo/attach_b.mp3']);
    expect(store.currentKey, 'attach_b.mp3');
    expect(service.calls, ['resume']);
  });

  test('seekBy juga keluar dari status selesai', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    runInAction(() {
      store.currentKey = 'note.mp3';
      store.completed = true;
      store.duration = const Duration(seconds: 10);
      store.position = const Duration(seconds: 10);
    });

    await store.seekBy(-3);

    expect(store.completed, isFalse);
    expect(store.position, const Duration(seconds: 7));
  });
}
