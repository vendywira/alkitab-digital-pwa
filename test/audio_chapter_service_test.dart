import 'dart:convert';

import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/audio_chapter_service.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_server.dart';
import 'harness.dart' show MemoryStorage;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('unduh menyimpan mp3 + timing, lalu bisa dibaca offline', () async {
    final zip = buildZip(const [1]);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    final api = ApiClient(dio: Dio()..httpClientAdapter = server);
    final storage = MemoryStorage();
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB Alkitab Suara',
        baseUrl: 'https://media.sabda.org/alkitab_audio/tb_alkitabsuara',
        karaokeVersion: 'tbsuara',
      ),
    );
    final service = AudioChapterService(api, storage, user);

    final chapter = await service.downloadChapter(
      audioId: 'tbsuara',
      karaokeVersion: 'tbsuara',
      bookId: 1,
      chapter: 1,
    );

    expect(chapter.verses.first.verse, 1);
    expect(storage.files.containsKey('audio_tbsuara_1_1'), isTrue);
    final timing = jsonDecode(
      utf8.decode(storage.files['timing_tbsuara_1_1']!),
    ) as Map<String, dynamic>;
    expect(timing['verses'], isA<List>());

    expect(
      await service.isCached(audioId: 'tbsuara', bookId: 1, chapter: 1),
      isTrue,
    );
    final cached = await service.loadCached(
      audioId: 'tbsuara',
      bookId: 1,
      chapter: 1,
    );
    expect(cached!.verses.length, 2);
  });

  test('sumber audio dicari lewat translation id', () async {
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
    final service = AudioChapterService(
      ApiClient(dio: Dio()),
      MemoryStorage(),
      user,
    );
    final source = await service.sourceFor('tb');
    expect(source!.audioId, 'tbsuara');
    expect(await service.sourceFor('bis'), isNull);
  });

  test('unduhan audio tercatat dan bisa dihapus dari daftar', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final zip = buildZip(const [1]);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    final api = ApiClient(dio: Dio()..httpClientAdapter = server);
    final storage = MemoryStorage();
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    final service = AudioChapterService(api, storage, user, prefs: prefs);

    await service.downloadChapter(
      audioId: 'tbsuara',
      karaokeVersion: 'tbsuara',
      bookId: 1,
      chapter: 1,
    );

    final list = audioDownloads(prefs);
    expect(list.length, 1);
    expect(list.first.bytes, greaterThan(0));

    await removeAudioDownload(storage, prefs, list.first);
    expect(audioDownloads(prefs), isEmpty);
    expect(storage.files.containsKey('audio_tbsuara_1_1'), isFalse);
    expect(storage.files.containsKey('timing_tbsuara_1_1'), isFalse);
  });
}
