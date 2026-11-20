import 'dart:io';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/content_package.dart';
import 'package:alkitab_pwa/core/services/download_service.dart';
import 'package:alkitab_pwa/core/services/sync_service.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content_bytes.dart';
import 'fake_server.dart';
import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late UserDb userDb;
  late Directory docs;
  late Uint8List goodDb;

  setUp(() async {
    userDb = UserDb(NativeDatabase.memory());
    docs = await useTempDocuments();
    goodDb = await fullContentBytes();
  });

  tearDown(() async {
    await userDb.close();
    await docs.delete(recursive: true);
  });

  SyncService service(
    ApiClient api,
    MemoryStorage storage,
    SharedPreferences prefs,
  ) => SyncService(api, DownloadService(api, storage), userDb, prefs, storage);

  test(
    'checksum tidak cocok: paket tidak disimpan, versi tidak naik',
    () async {
      SharedPreferences.setMockInitialValues({'content_version': 1});
      final prefs = await SharedPreferences.getInstance();
      final storage = MemoryStorage();
      final zip = buildZip([1, 2, 3]);
      final api = ApiClient(
        dio: Dio()
          ..httpClientAdapter = FakeServer(
            zip: zip,
            checksum: 'sha256:deadbeef',
          ),
      );

      expect(
        await service(api, storage, prefs).checkAndApply(),
        SyncOutcome.failed,
      );
      expect(prefs.getInt('content_version'), 1);
      expect(storage.files, isEmpty);
    },
  );

  test('checksum cocok dan DB bisa dibuka: pointer naik', () async {
    SharedPreferences.setMockInitialValues({'content_version': 1});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip(goodDb);
    final api = ApiClient(
      dio: Dio()
        ..httpClientAdapter = FakeServer(zip: zip, checksum: checksumOf(zip)),
    );

    expect(
      await service(api, storage, prefs).checkAndApply(),
      SyncOutcome.downloaded,
    );
    expect(prefs.getInt('content_version'), 2);
    expect(storage.files.containsKey('content_v2.db'), isTrue);
  });

  test('DB kosong lolos checksum: paket dibuang, pointer tetap', () async {
    SharedPreferences.setMockInitialValues({'content_version': 1});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip(const []);
    final api = ApiClient(
      dio: Dio()
        ..httpClientAdapter = FakeServer(zip: zip, checksum: checksumOf(zip)),
    );

    expect(
      await service(api, storage, prefs).checkAndApply(),
      SyncOutcome.failed,
    );
    expect(prefs.getInt('content_version'), 1);
    expect(storage.files, isEmpty);
    expect(sqliteFiles(docs), isEmpty);
  });

  test('schema DB tidak didukung: tidak diunduh', () async {
    SharedPreferences.setMockInitialValues({'content_version': 1});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip(goodDb);
    final api = ApiClient(
      dio: Dio()
        ..httpClientAdapter = FakeServer(
          zip: zip,
          checksum: checksumOf(zip),
          schemaVersion: 1,
        ),
    );

    expect(
      await service(api, storage, prefs).checkAndApply(),
      SyncOutcome.failed,
    );
    expect(prefs.getInt('content_version'), 1);
    expect(storage.files, isEmpty);
  });

  test('server lebih tua dari paket aktif: diabaikan', () async {
    SharedPreferences.setMockInitialValues({'content_version': 5});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip(goodDb);
    final api = ApiClient(
      dio: Dio()
        ..httpClientAdapter = FakeServer(
          zip: zip,
          checksum: checksumOf(zip),
          version: 4,
        ),
    );

    expect(
      await service(api, storage, prefs).checkAndApply(),
      SyncOutcome.serverOlder,
    );
    expect(prefs.getInt('content_version'), 5);
  });

  test('versi baru aktif setelah pointer naik', () async {
    SharedPreferences.setMockInitialValues({'content_version': 1});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip(goodDb);
    final api = ApiClient(
      dio: Dio()
        ..httpClientAdapter = FakeServer(zip: zip, checksum: checksumOf(zip)),
    );

    await service(api, storage, prefs).checkAndApply();

    expect(await activeContentVersion(prefs), 2);
    expect(await activePackage(prefs, storage), isNotNull);
  });
}
