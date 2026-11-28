import 'package:alkitab_pwa/core/services/audio_service.dart';
import 'package:alkitab_pwa/features/audio_player/audio_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' show runInAction;

import 'harness.dart' show MemoryStorage;

/// Menghindari plugin audio sungguhan; hanya mencatat perintah yang dikirim.
class _FakeAudioService extends AudioService {
  _FakeAudioService() : super(MemoryStorage());

  final calls = <String>[];

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> toggle() async => calls.add('toggle');

  @override
  Future<void> replay() async => calls.add('replay');

  @override
  Future<void> seek(Duration position) async => calls.add('seek');

  @override
  Future<Duration?> loadUrl(String url) async => null;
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
  });

  test('durasi tidak diketahui dan belum selesai: tetap jeda/putar', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    runInAction(() => store.currentKey = 'note.webm');

    await store.toggleKey('note.webm', mime: 'audio/webm');

    expect(service.calls, ['toggle']);
  });
}
