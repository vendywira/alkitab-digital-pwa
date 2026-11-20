import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/routes/router.dart';
import 'app/scope.dart';
import 'core/db/db_manager.dart';
import 'core/services/content_package.dart';
import 'core/network/api_client.dart';
import 'core/services/audio_service.dart';
import 'core/services/download_service.dart';
import 'core/services/storage_factory.dart';
import 'core/services/sync_service.dart';
import 'core/services/video_service.dart';
import 'features/audio_player/audio_store.dart';
import 'features/download_manager/download_store.dart';
import 'features/reader/bible_store.dart';
import 'features/reader/highlight_store.dart';
import 'features/settings/settings_store.dart';
import 'features/sync/sync_store.dart';
import 'features/video_player/video_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  final prefs = await SharedPreferences.getInstance();
  final manager = await DbManager.open(
    prefs,
    version: prefs.getInt(contentVersionKey) ?? 0,
  );

  final settings = SettingsStore(prefs)..load();
  final bible = BibleStore(manager.content);
  await bible.load();

  final highlights = HighlightStore(manager.user, manager.content);
  await highlights.load();

  final storage = DbStorageService();
  final audioService = AudioService(storage);
  final api = ApiClient();
  final downloadService = DownloadService(api, storage);

  final deps = AppDeps(
    bible: bible,
    highlights: highlights,
    settings: settings,
    downloads: DownloadStore(api, downloadService),
    sync: SyncStore(
      SyncService(api, downloadService, manager.user, prefs),
    ),
    audio: AudioStore(audioService),
    video: VideoStore(VideoService()),
    storage: storage,
    audioService: audioService,
  );

  deps.audio.init();

  final onboardingDone = prefs.getBool('onboarding_done') ?? false;
  final router = createRouter(onboardingDone ? '/baca' : '/onboarding');

  runApp(AlkitabApp(deps: deps, router: router));
}
