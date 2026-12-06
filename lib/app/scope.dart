import 'package:flutter/widgets.dart';

import '../core/services/audio_service.dart';
import '../core/services/content_switcher.dart';
import '../core/services/storage_factory.dart';
import '../features/audio_player/audio_store.dart';
import '../features/download_manager/download_store.dart';
import '../features/reader/bible_store.dart';
import '../features/reader/highlight_store.dart';
import '../features/settings/settings_store.dart';
import '../features/sync/sync_store.dart';
import '../features/video_player/video_store.dart';

/// Tujuh store wajib (frontend.md §5) + service media.
class AppScope extends InheritedWidget {
  const AppScope({
    required this.bible,
    required this.highlights,
    required this.settings,
    required this.downloads,
    required this.sync,
    required this.audio,
    required this.video,
    required this.storage,
    required this.audioService,
    required this.switcher,
    required super.child,
    super.key,
  });

  final BibleStore bible;
  final HighlightStore highlights;
  final SettingsStore settings;
  final DownloadStore downloads;
  final SyncStore sync;
  final AudioStore audio;
  final VideoStore video;
  final StorageService storage;
  final AudioService audioService;
  final ContentSwitcher switcher;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope tidak ditemukan di atas widget ini');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}

/// Kumpulan dependensi yang dibuat sekali saat bootstrap.
class AppDeps {
  const AppDeps({
    required this.bible,
    required this.highlights,
    required this.settings,
    required this.downloads,
    required this.sync,
    required this.audio,
    required this.video,
    required this.storage,
    required this.audioService,
    required this.switcher,
  });

  final BibleStore bible;
  final HighlightStore highlights;
  final SettingsStore settings;
  final DownloadStore downloads;
  final SyncStore sync;
  final AudioStore audio;
  final VideoStore video;
  final StorageService storage;
  final AudioService audioService;
  final ContentSwitcher switcher;
}
