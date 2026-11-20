import 'dart:convert';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/download_service.dart';
import 'package:alkitab_pwa/core/services/sync_service.dart';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

/// Server palsu: manifest + ZIP berisi DB tiruan.
class FakeServer implements HttpClientAdapter {
  FakeServer({required this.zip, required this.checksum});

  final Uint8List zip;
  final String checksum;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.endsWith('/api/manifest')) {
      return ResponseBody.fromString(
        jsonEncode({
          'translation': {'id': 'tb', 'name': 'Terjemahan Baru', 'abbreviation': 'TB'},
          'content': {
            'version': 2,
            'zip_url': '/api/download/alkitab_tb_v2.zip',
            'zip_size': zip.length,
            'zip_checksum': checksum,
            'db_schema_version': 1,
          },
          'audio_packages': [],
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromBytes(zip, 200);
  }

  @override
  void close({bool force = false}) {}
}

Uint8List buildZip(List<int> dbBytes) {
  final archive = Archive()
    ..addFile(ArchiveFile('alkitab_content.db', dbBytes.length, dbBytes));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

String checksumOf(Uint8List bytes) => 'sha256:${sha256.convert(bytes)}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late UserDb userDb;
  setUp(() => userDb = UserDb(NativeDatabase.memory()));
  tearDown(() => userDb.close());

  test('checksum tidak cocok: paket tidak disimpan, versi tidak naik', () async {
    SharedPreferences.setMockInitialValues({'content_version': 1});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip([1, 2, 3]);
    final api = ApiClient(dio: Dio()..httpClientAdapter = FakeServer(zip: zip, checksum: 'sha256:deadbeef'));
    final service = SyncService(api, DownloadService(api, storage), userDb, prefs, storage);

    expect(await service.checkAndApply(), SyncOutcome.failed);
    expect(prefs.getInt('content_version'), 1);
    expect(storage.files, isEmpty);
  });

  test('checksum cocok: paket tersimpan dan pointer naik', () async {
    SharedPreferences.setMockInitialValues({'content_version': 1});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip([1, 2, 3]);
    final api = ApiClient(dio: Dio()..httpClientAdapter = FakeServer(zip: zip, checksum: checksumOf(zip)));
    final service = SyncService(api, DownloadService(api, storage), userDb, prefs, storage);

    expect(await service.checkAndApply(), SyncOutcome.downloaded);
    expect(prefs.getInt('content_version'), 2);
    expect(storage.files.containsKey('content_v2.db'), isTrue);
  });

  test('server lebih tua dari paket aktif: diabaikan', () async {
    SharedPreferences.setMockInitialValues({'content_version': 5});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip([1]);
    final api = ApiClient(dio: Dio()..httpClientAdapter = FakeServer(zip: zip, checksum: checksumOf(zip)));
    final service = SyncService(api, DownloadService(api, storage), userDb, prefs, storage);

    expect(await service.checkAndApply(), SyncOutcome.serverOlder);
    expect(prefs.getInt('content_version'), 5);
  });
}
