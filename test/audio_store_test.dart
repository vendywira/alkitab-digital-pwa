import 'dart:convert';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/audio_chapter.dart';
import 'package:alkitab_pwa/core/services/audio_chapter_service.dart';
import 'package:alkitab_pwa/core/services/audio_service.dart';
import 'package:alkitab_pwa/features/audio_player/audio_store.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:mobx/mobx.dart' show runInAction;

import 'fake_server.dart';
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
  test('cakupan per kitab membatasi audio, kosong = pakai perjanjian', () {
    final store = AudioStore(_FakeAudioService());
    runInAction(() {
      store.audioPb = true;
      store.audioBooks = {40};
    });
    expect(store.supportsBook(40, 'PB'), isTrue);
    expect(store.supportsBook(45, 'PB'), isFalse);

    runInAction(() => store.audioBooks = const {});
    expect(store.supportsBook(45, 'PB'), isTrue);
  });

  test('manifest membaca cakupan kitab audio', () {
    final toraja = ManifestAudio.fromJson({
      'id': 'toraja',
      'testaments': ['PB'],
      'books': [40],
    });
    expect(toraja.books, {40});
    expect(toraja.testaments, {'PB'});

    // Server lama tanpa `books`: semua kitab di perjanjian dianggap ada.
    expect(ManifestAudio.fromJson({'id': 'tbsuara'}).books, isEmpty);
  });

  test('books sumber audio tersimpan di DB pengguna', () async {
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'toraja',
        audioId: 'toraja',
        name: 'Toraja',
        baseUrl: 'u',
        karaokeVersion: 'toraja',
        testaments: const Value('PB'),
        books: const Value('40'),
      ),
    );
    final row = await user.audioSourceFor('toraja');
    expect(row!.books, '40');
    expect(row.testaments, 'PB');
  });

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

  test('posisi audio memilih ayat aktif', () {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    runInAction(() {
      store.chapterTimings = const [
        VerseTiming(verse: 1, begin: 10, end: 20),
        VerseTiming(verse: 2, begin: 20, end: 35),
      ];
    });

    store.syncPlayerState(
      processingState: ProcessingState.ready,
      playing: true,
      position: const Duration(seconds: 25),
      duration: const Duration(seconds: 35),
    );

    expect(store.activeVerse, 2);
  });

  test('follow audio bisa dihentikan dan dilanjutkan', () {
    final service = _FakeAudioService();
    final store = AudioStore(service);

    store.setFollowAudio(false);
    expect(store.followAudio, isFalse);

    store.resumeFollowing();
    expect(store.followAudio, isTrue);
  });

  test('tanpa service pasal, prepareChapter gagal dengan pesan', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);

    final ok = await store.prepareChapter(
      translationId: 'tb',
      bookId: 1,
      chapter: 1,
    );

    expect(ok, isFalse);
    expect(store.error, isNotNull);
  });

  test('habis memutar: lanjut otomatis bila pasal berikutnya sudah cache', () async {
    final audio = _FakeAudioService();
    final storage = audio.storage;
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB',
        baseUrl: 'u',
        karaokeVersion: 'tbsuara',
      ),
    );
    for (final chapter in [1, 2]) {
      await storage.saveFile('audio_tbsuara_1_$chapter', Uint8List(1));
      await storage.saveFile(
        'timing_tbsuara_1_$chapter',
        Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'audio_url': 'https://x/$chapter.mp3',
              'verses': [
                {'verse': 1, 'begin': 0, 'end': 10},
                {'verse': 2, 'begin': 10, 'end': 20},
              ],
            }),
          ),
        ),
      );
    }
    final chapters = AudioChapterService(
      ApiClient(dio: Dio()),
      storage,
      user,
    );
    final store = AudioStore(
      audio,
      chapters: chapters,
      nextChapterOf: (bookId, chapter) => (bookId, chapter + 1),
    );

    await store.playChapter(translationId: 'tb', bookId: 1, chapter: 1);
    expect(store.activeChapter, 1);

    store.syncPlayerState(
      processingState: ProcessingState.completed,
      playing: false,
      position: const Duration(seconds: 20),
      duration: const Duration(seconds: 20),
    );
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }

    expect(store.activeChapter, 2);
  });

  test('habis memutar: unduh otomatis bila pasal berikutnya belum cache', () async {
    final zip = buildZip(const [1]);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    final audio = _FakeAudioService();
    final storage = audio.storage;
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB',
        baseUrl: 'u',
        karaokeVersion: 'tbsuara',
      ),
    );
    await storage.saveFile('audio_tbsuara_1_1', Uint8List(1));
    await storage.saveFile(
      'timing_tbsuara_1_1',
      Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'audio_url': 'https://x/1.mp3',
            'verses': [
              {'verse': 1, 'begin': 0, 'end': 20},
            ],
          }),
        ),
      ),
    );
    final chapters = AudioChapterService(
      ApiClient(dio: Dio()..httpClientAdapter = server),
      storage,
      user,
    );
    final store = AudioStore(
      audio,
      chapters: chapters,
      nextChapterOf: (bookId, chapter) => (bookId, chapter + 1),
    );

    await store.playChapter(translationId: 'tb', bookId: 1, chapter: 1);
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(
      await chapters.isCached(audioId: 'tbsuara', bookId: 1, chapter: 2),
      isTrue,
    );

    store.syncPlayerState(
      processingState: ProcessingState.completed,
      playing: false,
      position: const Duration(seconds: 20),
      duration: const Duration(seconds: 20),
    );
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }

    expect(store.activeChapter, 2);
  });

  test('putar satu ayat: mulai di begin ayat dan sorot ayat itu', () async {
    final audio = _FakeAudioService();
    final storage = audio.storage;
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB',
        baseUrl: 'u',
        karaokeVersion: 'tbsuara',
      ),
    );
    await storage.saveFile('audio_tbsuara_1_1', Uint8List(1));
    await storage.saveFile(
      'timing_tbsuara_1_1',
      Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'audio_url': 'https://x/1.mp3',
            'verses': [
              {'verse': 1, 'begin': 0, 'end': 10},
              {'verse': 2, 'begin': 10, 'end': 20},
            ],
          }),
        ),
      ),
    );
    final chapters = AudioChapterService(
      ApiClient(dio: Dio()),
      storage,
      user,
    );
    final store = AudioStore(audio, chapters: chapters);

    await store.playVerse(
      translationId: 'tb',
      bookId: 1,
      chapter: 1,
      verse: 2,
    );

    expect(store.activeVerse, 2);
    expect(store.position, const Duration(seconds: 10));
    expect(audio.calls.contains('resume'), isTrue);
  });

  test('putar rentang ayat: mulai di ayat pertama', () async {
    final audio = _FakeAudioService();
    final storage = audio.storage;
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB',
        baseUrl: 'u',
        karaokeVersion: 'tbsuara',
      ),
    );
    await storage.saveFile('audio_tbsuara_1_1', Uint8List(1));
    await storage.saveFile(
      'timing_tbsuara_1_1',
      Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'audio_url': 'https://x/1.mp3',
            'verses': [
              {'verse': 1, 'begin': 0, 'end': 10},
              {'verse': 2, 'begin': 10, 'end': 20},
              {'verse': 3, 'begin': 20, 'end': 30},
            ],
          }),
        ),
      ),
    );
    final chapters = AudioChapterService(
      ApiClient(dio: Dio()),
      storage,
      user,
    );
    final store = AudioStore(audio, chapters: chapters);

    await store.playVerse(
      translationId: 'tb',
      bookId: 1,
      chapter: 1,
      verse: 1,
      endVerse: 3,
    );

    expect(store.activeVerse, 1);
    expect(store.position, Duration.zero);
    expect(audio.calls.contains('resume'), isTrue);
  });
}
