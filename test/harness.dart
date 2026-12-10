import 'dart:typed_data';

import 'package:alkitab_pwa/app/app.dart';
import 'package:alkitab_pwa/app/routes/router.dart';
import 'package:alkitab_pwa/app/scope.dart';
import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/seed.dart';
import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/services/audio_chapter_service.dart';
import 'package:alkitab_pwa/core/services/audio_service.dart';
import 'package:alkitab_pwa/core/services/content_switcher.dart';
import 'package:alkitab_pwa/core/services/download_service.dart';
import 'package:alkitab_pwa/core/services/storage_service.dart';
import 'package:alkitab_pwa/core/services/sync_service.dart';
import 'package:alkitab_pwa/core/services/video_service.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/features/audio_player/audio_store.dart';
import 'package:alkitab_pwa/features/download_manager/download_store.dart';
import 'package:alkitab_pwa/features/reader/bible_store.dart';
import 'package:alkitab_pwa/features/reader/highlight_store.dart';
import 'package:alkitab_pwa/features/settings/settings_store.dart';
import 'package:alkitab_pwa/features/sync/sync_store.dart';
import 'package:alkitab_pwa/features/video_player/video_store.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryStorage implements StorageService {
  final files = <String, Uint8List>{};

  @override
  Future<void> saveFile(String key, Uint8List bytes) async =>
      files[key] = bytes;

  @override
  Future<Uint8List?> readFile(String key) async => files[key];

  @override
  Future<bool> exists(String key) async => files.containsKey(key);

  @override
  Future<void> deleteFile(String key) async => files.remove(key);

  @override
  Future<String> getMediaUrl(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async => files.containsKey(key) ? 'blob:demo/$key' : '';

  @override
  Future<void> rename(String oldKey, String newKey) async {
    final bytes = files.remove(oldKey);
    if (bytes != null) files[newKey] = bytes;
  }
}

class Harness {
  Harness(this.content, this.user, this.deps);

  final ContentDb content;
  final UserDb user;
  final AppDeps deps;

  Widget app([String location = '/baca']) =>
      AlkitabApp(deps: deps, router: createRouter(location));

  Future<void> close() async {
    await content.close();
    await user.close();
  }
}

Future<Harness> makeHarness({bool demo = true, ApiClient? client}) async {
  SharedPreferences.setMockInitialValues({'onboarding_done': true});
  final prefs = await SharedPreferences.getInstance();

  final content = ContentDb(DatabaseConnection(NativeDatabase.memory()));
  final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
  await SeedService.seedContent(content);

  final bible = BibleStore(content);
  await bible.load();
  final highlights = HighlightStore(user, content);
  if (demo) await highlights.seedDemo();
  await highlights.load();

  final settings = SettingsStore(prefs)..load();
  final storage = MemoryStorage();
  final audioService = AudioService(storage);
  final api = client ?? ApiClient();
  final downloadService = DownloadService(api, storage);
  await AudioChapterService.ensureDefaults(user);
  final chapters = AudioChapterService(api, storage, user, prefs: prefs);
  final switcher = ContentSwitcher(
    storage: storage,
    prefs: prefs,
    bible: bible,
    highlights: highlights,
    settings: settings,
  );

  final deps = AppDeps(
    bible: bible,
    highlights: highlights,
    settings: settings,
    downloads: DownloadStore(api, downloadService, prefs: prefs, user: user),
    sync: SyncStore(SyncService(api, downloadService, user, prefs, storage)),
    audio: AudioStore(
      audioService,
      chapters: chapters,
      nextChapterOf: bible.nextChapter,
      previousChapterOf: bible.previousChapter,
      chapterTitleOf: bible.chapterTitle,
      testamentOfBook: bible.testamentOf,
    ),
    video: VideoStore(VideoService()),
    storage: storage,
    audioService: audioService,
    switcher: switcher,
  );
  await deps.audio.refreshAvailability('tb');

  return Harness(content, user, deps);
}
