import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../db/user_db.dart';
import '../network/api_client.dart';
import 'audio_chapter.dart';
import 'storage_service.dart';

/// Sumber audio + cache timing/mp3 per pasal untuk satu terjemahan.
class AudioChapterService {
  AudioChapterService(this.api, this.storage, this.user);

  final ApiClient api;
  final StorageService storage;
  final UserDb user;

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
    await storage.saveFile(audioKey(audioId, bookId, chapter), mp3);
    await storage.saveFile(
      timingKey(audioId, bookId, chapter),
      Uint8List.fromList(utf8.encode(jsonEncode(data.toJson()))),
    );
    return data;
  }
}
