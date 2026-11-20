import 'dart:io';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/bootstrap.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/content_package.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'content_bytes.dart';
import 'fake_server.dart';
import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docs;

  setUp(() async {
    docs = await useTempDocuments();
  });

  tearDown(() => docs.delete(recursive: true));

  ApiClient client(FakeServer server) =>
      ApiClient(dio: Dio()..httpClientAdapter = server);

  test('paket tidak lengkap ditolak, unduh ulang memakai byte baru', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final empty = buildZip(const []);
    final server = FakeServer(zip: empty, checksum: checksumOf(empty));
    final api = client(server);

    await expectLater(
      bootstrap(prefs, storage, api: api, refresh: false),
      throwsA(isA<ContentInstallException>()),
    );
    expect(await activeContentVersion(prefs), 0);
    expect(storage.files, isEmpty);
    expect(
      sqliteFiles(docs)
          .where((f) => p.basename(f.path).startsWith('alkitab_content_pkg')),
      isEmpty,
    );

    // Server diperbaiki pada versi yang sama: file DB sisa percobaan pertama
    // harus sudah dihapus, kalau tidak paket baru tidak akan pernah dipakai.
    final good = buildZip(await fullContentBytes());
    server.zip = good;
    server.checksum = checksumOf(good);

    await bootstrap(prefs, storage, api: api, refresh: false);

    expect(await activeContentVersion(prefs), 2);
    expect(storage.files.containsKey('content_v2.db'), isTrue);
    expect(
      sqliteFiles(docs).map((f) => p.basename(f.path)),
      contains('alkitab_content_pkg2.sqlite'),
    );
  });

  test('peluncuran kedua memakai paket tersimpan tanpa manifest', () async {
    final good = await fullContentBytes();
    SharedPreferences.setMockInitialValues({'content_version': 2});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage()..files['content_v2.db'] = good;
    final zip = buildZip(good);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));

    await bootstrap(
      prefs,
      storage,
      api: client(server),
      refresh: false,
    );

    expect(server.manifestCalls, 0);
  });

  test('schema DB tidak didukung: berhenti sebelum unduh', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final good = buildZip(await fullContentBytes());
    final server = FakeServer(
      zip: good,
      checksum: checksumOf(good),
      schemaVersion: 2,
    );

    await expectLater(
      bootstrap(prefs, storage, api: client(server), refresh: false),
      throwsA(isA<ContentInstallException>()),
    );
    expect(storage.files, isEmpty);
  });

  test('pointer turun kalau versi aktif tidak punya paket', () async {
    SharedPreferences.setMockInitialValues({'content_version': 5});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final zip = buildZip(await fullContentBytes());
    final server =
        FakeServer(zip: zip, checksum: checksumOf(zip), version: 1);

    await bootstrap(prefs, storage, api: client(server), refresh: false);

    expect(await activeContentVersion(prefs), 1);
  });

  test('paket versi sebelumnya dihapus setelah versi baru aktif', () async {
    final good = await fullContentBytes();
    SharedPreferences.setMockInitialValues({
      'content_version': 2,
      'content_previous_version': 1,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage()
      ..files['content_v2.db'] = good
      ..files['content_v1.db'] = Uint8List.fromList([1]);
    final oldDb = File(p.join(docs.path, 'alkitab_content_pkg1.sqlite'))
      ..writeAsBytesSync([1]);
    final zip = buildZip(good);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));

    await bootstrap(prefs, storage, api: client(server), refresh: false);

    expect(storage.files.containsKey('content_v1.db'), isFalse);
    expect(oldDb.existsSync(), isFalse);
    expect(prefs.getInt('content_previous_version'), isNull);
  });
}
