import 'package:dio/dio.dart';

class Manifest {
  const Manifest({
    required this.translationId,
    required this.translationName,
    required this.abbreviation,
    required this.version,
    required this.zipUrl,
    required this.zipChecksum,
    required this.zipSize,
    required this.dbSchemaVersion,
  });

  final String translationId;
  final String translationName;
  final String abbreviation;
  final int version;
  final String zipUrl;
  final String zipChecksum;
  final int zipSize;
  final int dbSchemaVersion;

  factory Manifest.fromJson(Map<String, dynamic> json) {
    final t = (json['translation'] ?? const {}) as Map<String, dynamic>;
    final c = (json['content'] ?? const {}) as Map<String, dynamic>;
    return Manifest(
      translationId: '${t['id'] ?? 'tb'}',
      translationName: '${t['name'] ?? 'Terjemahan Baru'}',
      abbreviation: '${t['abbreviation'] ?? 'TB'}',
      version: (c['version'] as num?)?.toInt() ?? 1,
      zipUrl: '${c['zip_url'] ?? ''}',
      zipChecksum: '${c['zip_checksum'] ?? ''}',
      zipSize: (c['zip_size'] as num?)?.toInt() ?? 0,
      dbSchemaVersion: (c['db_schema_version'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Network hanya untuk manifest / download / sync.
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

  Future<Manifest> manifest() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/manifest');
    return Manifest.fromJson(res.data ?? const {});
  }

  Future<List<int>> download(String path) async {
    final res = await _dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return res.data ?? const [];
  }
}
