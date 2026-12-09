import 'package:dio/dio.dart';

import '../services/audio_chapter.dart';

class ManifestAudio {
  const ManifestAudio({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.karaokeVersion,
    this.hasTimings = true,
    this.testaments = const {'PL', 'PB'},
    this.books = const {},
  });

  final String id;
  final String name;
  final String baseUrl;
  final String karaokeVersion;
  final bool hasTimings;

  /// Perjanjian yang punya audio: `PL`, `PB`, atau keduanya.
  final Set<String> testaments;

  /// Nomor kitab kanonik (1-66) yang punya audio. Kosong = semua kitab di
  /// [testaments]; dipakai untuk versi yang cakupannya tidak merata.
  final Set<int> books;

  factory ManifestAudio.fromJson(Map<String, dynamic> json) {
    final list = json['testaments'];
    final bookList = json['books'];
    return ManifestAudio(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      baseUrl: '${json['base_url'] ?? ''}',
      karaokeVersion: '${json['karaoke_version'] ?? ''}',
      hasTimings: json['has_timings'] != false,
      testaments: list is List && list.isNotEmpty
          ? {for (final t in list) '$t'}
          : const {'PL', 'PB'},
      books: bookList is List
          ? {
              for (final b in bookList)
                if (b is num)
                  b.toInt()
                else if (b is String && int.tryParse(b) != null)
                  int.parse(b),
            }
          : const {},
    );
  }
}

class Manifest {
  const Manifest({
    required this.translationId,
    required this.translationName,
    required this.abbreviation,
    this.language = 'id',
    required this.version,
    required this.zipUrl,
    required this.zipChecksum,
    required this.zipSize,
    required this.dbSchemaVersion,
    this.audio,
  });

  final String translationId;
  final String translationName;
  final String abbreviation;
  final String language;
  final int version;
  final String zipUrl;
  final String zipChecksum;
  final int zipSize;
  final int dbSchemaVersion;

  /// Sumber audio untuk terjemahan ini; null bila tidak ada.
  final ManifestAudio? audio;

  factory Manifest.fromJson(Map<String, dynamic> json) {
    final t = (json['translation'] ?? const {}) as Map<String, dynamic>;
    final c = (json['content'] ?? const {}) as Map<String, dynamic>;
    return Manifest(
      translationId: '${t['id'] ?? 'tb'}',
      translationName: '${t['name'] ?? 'Terjemahan Baru'}',
      abbreviation: '${t['abbreviation'] ?? 'TB'}',
      language: '${t['language'] ?? 'id'}',
      version: (c['version'] as num?)?.toInt() ?? 1,
      zipUrl: '${c['zip_url'] ?? ''}',
      zipChecksum: '${c['zip_checksum'] ?? ''}',
      zipSize: (c['zip_size'] as num?)?.toInt() ?? 0,
      dbSchemaVersion: (c['db_schema_version'] as num?)?.toInt() ?? 1,
      audio: json['audio'] is Map<String, dynamic>
          ? ManifestAudio.fromJson(json['audio'] as Map<String, dynamic>)
          : null,
    );
  }
}

/// Network hanya untuk manifest / download / sync.
class CommentaryBlock {
  const CommentaryBlock({
    required this.type,
    required this.text,
    required this.depth,
  });

  /// `heading` atau `text`.
  final String type;
  final String text;

  /// Tingkat outline (0 = terluar); penomoran sudah ada di [text].
  final int depth;

  factory CommentaryBlock.fromJson(Map<String, dynamic> json) =>
      CommentaryBlock(
        type: '${json['type'] ?? 'text'}',
        text: '${json['text'] ?? ''}',
        depth: (json['depth'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'type': type,
    'text': text,
    'depth': depth,
  };
}

/// Satu bagian tafsiran untuk satu perikop dalam rentang ayat.
class CommentarySection {
  const CommentarySection({
    required this.reference,
    required this.verse,
    required this.verseEnd,
    required this.blocks,
  });

  final String reference;
  final int verse;
  final int verseEnd;
  final List<CommentaryBlock> blocks;

  factory CommentarySection.fromJson(Map<String, dynamic> json) =>
      CommentarySection(
        reference: '${json['reference'] ?? ''}',
        verse: (json['verse'] as num?)?.toInt() ?? 0,
        verseEnd: (json['verse_end'] as num?)?.toInt() ?? 0,
        blocks: [
          for (final item in (json['blocks'] as List?) ?? const [])
            if (item is Map<String, dynamic>) CommentaryBlock.fromJson(item),
        ],
      );

  Map<String, dynamic> toJson() => {
    'reference': reference,
    'verse': verse,
    'verse_end': verseEnd,
    'blocks': [for (final block in blocks) block.toJson()],
  };
}

class Commentary {
  const Commentary({
    required this.reference,
    required this.blocks,
    this.sections = const [],
  });

  final String reference;
  final List<CommentaryBlock> blocks;

  /// Bagian per perikop untuk tafsiran rentang; kosong untuk ayat tunggal.
  final List<CommentarySection> sections;

  factory Commentary.fromJson(Map<String, dynamic> json) => Commentary(
    reference: '${json['reference'] ?? ''}',
    blocks: [
      for (final item in (json['blocks'] as List?) ?? const [])
        if (item is Map<String, dynamic>) CommentaryBlock.fromJson(item),
    ],
    sections: [
      for (final item in (json['sections'] as List?) ?? const [])
        if (item is Map<String, dynamic>) CommentarySection.fromJson(item),
    ],
  );

  Map<String, dynamic> toJson() => {
    'reference': reference,
    'blocks': [for (final block in blocks) block.toJson()],
    if (sections.isNotEmpty)
      'sections': [for (final section in sections) section.toJson()],
  };
}

class ApiClient {
  ApiClient({Dio? dio, String? baseUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl ?? defaultBaseUrl,
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(minutes: 5),
            ),
          );

  static const defaultBaseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://api.alkitab-anda.com',
  );

  final Dio _dio;

  Dio get dio => _dio;

  /// Manifest satu terjemahan; [translationId] kosong = terjemahan default.
  Future<Manifest> manifest({String? translationId}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/manifest',
      queryParameters: translationId == null || translationId.isEmpty
          ? null
          : {'id': translationId},
    );
    return Manifest.fromJson(res.data ?? const {});
  }

  /// Katalog terjemahan yang tersedia di server.
  Future<List<Manifest>> translations() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/translations');
    final items = (res.data?['translations'] as List?) ?? const [];
    return [
      for (final item in items)
        if (item is Map<String, dynamic>) Manifest.fromJson(item),
    ];
  }

  /// Tafsiran ayat atau rentang dari backend (teks polos, sudah dibersihkan).
  Future<Commentary> commentary({
    required int bookId,
    required int chapter,
    required int verse,
    int? endVerse,
  }) async {
    final span = endVerse != null && endVerse > verse
        ? '$verse-$endVerse'
        : '$verse';
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/commentary',
      queryParameters: {'book': bookId, 'chapter': chapter, 'verse': span},
    );
    return Commentary.fromJson(res.data ?? const {});
  }

  Future<AudioChapter> audioTimings({
    required String version,
    required int bookId,
    required int chapter,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/audio/timings',
      queryParameters: {
        'version': version,
        'book': bookId,
        'chapter': chapter,
      },
    );
    return AudioChapter.fromJson(res.data ?? <String, dynamic>{});
  }

  Future<List<int>> download(String path) async {
    final res = await _dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return res.data ?? const [];
  }
}
