import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/user_db.dart';
import '../network/api_client.dart';
import 'audio_chapter.dart';
import 'storage_service.dart';

/// Satu pasal audio yang tersimpan di perangkat.
class AudioDownloadInfo {
  const AudioDownloadInfo({
    required this.audioId,
    required this.bookId,
    required this.chapter,
    required this.bytes,
  });

  final String audioId;
  final int bookId;
  final int chapter;
  final int bytes;

  factory AudioDownloadInfo.fromJson(Map<String, dynamic> json) =>
      AudioDownloadInfo(
        audioId: '${json['audio_id'] ?? ''}',
        bookId: (json['book'] as num?)?.toInt() ?? 0,
        chapter: (json['chapter'] as num?)?.toInt() ?? 0,
        bytes: (json['bytes'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'audio_id': audioId,
    'book': bookId,
    'chapter': chapter,
    'bytes': bytes,
  };
}

const String audioDownloadsKey = 'audio_downloads_v1';

List<AudioDownloadInfo> audioDownloads(SharedPreferences prefs) {
  final raw = prefs.getString(audioDownloadsKey);
  if (raw == null || raw.isEmpty) return const [];
  try {
    final json = jsonDecode(raw);
    if (json is! List) return const [];
    return [
      for (final e in json)
        if (e is Map<String, dynamic>) AudioDownloadInfo.fromJson(e),
    ];
  } catch (_) {
    return const [];
  }
}

Future<void> recordAudioDownload(
  SharedPreferences prefs, {
  required String audioId,
  required int bookId,
  required int chapter,
  required int bytes,
}) async {
  final list = audioDownloads(prefs).toList()
    ..removeWhere(
      (e) => e.audioId == audioId && e.bookId == bookId && e.chapter == chapter,
    );
  list.add(
    AudioDownloadInfo(
      audioId: audioId,
      bookId: bookId,
      chapter: chapter,
      bytes: bytes,
    ),
  );
  await prefs.setString(
    audioDownloadsKey,
    jsonEncode([for (final e in list) e.toJson()]),
  );
}

Future<void> removeAudioDownload(
  StorageService storage,
  SharedPreferences prefs,
  AudioDownloadInfo info,
) async {
  await storage.deleteFile(
    AudioChapterService.audioKey(info.audioId, info.bookId, info.chapter),
  );
  await storage.deleteFile(
    AudioChapterService.timingKey(info.audioId, info.bookId, info.chapter),
  );
  final list = audioDownloads(prefs).toList()
    ..removeWhere(
      (e) =>
          e.audioId == info.audioId &&
          e.bookId == info.bookId &&
          e.chapter == info.chapter,
    );
  await prefs.setString(
    audioDownloadsKey,
    jsonEncode([for (final e in list) e.toJson()]),
  );
}

/// Sumber audio + cache timing/mp3 per pasal untuk satu terjemahan.
class AudioChapterService {
  AudioChapterService(this.api, this.storage, this.user, {this.prefs});

  final ApiClient api;
  final StorageService storage;
  final UserDb user;

  /// Untuk mencatat pasal audio yang tersimpan (daftar unduhan offline).
  final SharedPreferences? prefs;

  /// Default TB agar audio jalan sebelum manifest diunduh.
  static Future<void> ensureDefaults(UserDb user) async {
    if (await user.audioSourceFor('tb') != null) return;
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB Alkitab Suara',
        baseUrl: 'https://media.sabda.org/alkitab_audio/tb_alkitabsuara',
        karaokeVersion: 'tbsuara',
      ),
    );
  }

  Future<AudioSourceRow?> sourceFor(String translationId) =>
      user.audioSourceFor(translationId);

  static String audioKey(String audioId, int bookId, int chapter) =>
      'audio_${audioId}_${bookId}_$chapter';

  static String timingKey(String audioId, int bookId, int chapter) =>
      'timing_${audioId}_${bookId}_$chapter';

  Future<bool> isCached({
    required String audioId,
    required int bookId,
    required int chapter,
  }) async {
    final audio = await storage.readFile(audioKey(audioId, bookId, chapter));
    final timing = await storage.readFile(timingKey(audioId, bookId, chapter));
    return audio != null && timing != null;
  }

  Future<AudioChapter?> loadCached({
    required String audioId,
    required int bookId,
    required int chapter,
  }) async {
    final bytes = await storage.readFile(timingKey(audioId, bookId, chapter));
    if (bytes == null) return null;
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, dynamic>) return null;
    return AudioChapter.fromJson(json);
  }

  Future<AudioChapter> downloadChapter({
    required String audioId,
    required String karaokeVersion,
    required int bookId,
    required int chapter,
    void Function(double progress)? onProgress,
  }) async {
    final data = await api.audioTimings(
      version: karaokeVersion,
      bookId: bookId,
      chapter: chapter,
    );
    final res = await api.dio.get<List<int>>(
      data.audioUrl,
      options: Options(responseType: ResponseType.bytes),
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
    );
    final mp3 = Uint8List.fromList(res.data ?? const []);
    if (mp3.isEmpty) throw StateError('audio kosong');
    final timing = Uint8List.fromList(utf8.encode(jsonEncode(data.toJson())));
    await storage.saveFile(audioKey(audioId, bookId, chapter), mp3);
    await storage.saveFile(timingKey(audioId, bookId, chapter), timing);
    final prefs = this.prefs;
    if (prefs != null) {
      await recordAudioDownload(
        prefs,
        audioId: audioId,
        bookId: bookId,
        chapter: chapter,
        bytes: mp3.length + timing.length,
      );
    }
    return data;
  }
}
