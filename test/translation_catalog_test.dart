import 'dart:io';

import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/download_service.dart';
import 'package:alkitab_pwa/features/download_manager/download_store.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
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

  test('katalog dari server bisa diunduh lalu diaktifkan', () async {
    final good = await fullContentBytes();
    final zip = buildZip(good);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    server.catalogueOverride = [
      server.entry(),
      server.entry(
        id: 'bis',
        name: 'Bahasa Indonesia Sehari-hari',
        abbreviation: 'BIS',
      ),
    ];

    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'content_version': 2,
      'content_translation': 'tb',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final api = client(server);
    final store = DownloadStore(
      api,
      DownloadService(api, storage),
      prefs: prefs,
    );

    await store.loadTranslations();

    expect(store.error, isNull);
    expect(store.translations.map((t) => t.translationId), ['tb', 'bis']);
    expect(
      store.translations[1].translationName,
      'Bahasa Indonesia Sehari-hari',
    );
    expect(store.activeTranslation, 'tb');
    expect(store.activeVersion, 2);

    final ok = await store.downloadTranslation(store.translations[1]);

    expect(ok, isTrue, reason: store.error);
    expect(store.error, isNull);
    expect(store.activeTranslation, 'bis');
    expect(store.activeVersion, 2);
    expect(prefs.getString('content_translation'), 'bis');
    expect(prefs.getInt('content_version'), 2);
    expect(prefs.getString('translation'), 'BIS');
    expect(storage.files.containsKey('content_bis_v2.db'), isTrue);
  });

  test('paket rusak tidak mengganti terjemahan aktif', () async {
    final good = await fullContentBytes();
    final server = FakeServer(
      zip: buildZip(good),
      checksum: checksumOf(buildZip(good)),
    );
    final storage = MemoryStorage();
    final api = client(server);

    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'content_version': 1,
      'content_translation': 'tb',
    });
    final prefs = await SharedPreferences.getInstance();
    final store = DownloadStore(
      api,
      DownloadService(api, storage),
      prefs: prefs,
    );
    await store.loadTranslations();

    // Server mengirim checksum untuk isi lain: unduhan harus ditolak.
    server.zip = buildZip(const [1, 2, 3]);

    final ok = await store.downloadTranslation(store.translations.first);

    expect(ok, isFalse);
    expect(store.error, isNotNull);
    expect(store.activeTranslation, 'tb');
    expect(prefs.getString('content_translation'), 'tb');
    expect(prefs.getInt('content_version'), 1);
  });

  test('server lama tanpa katalog memakai manifest aktif', () async {
    final good = await fullContentBytes();
    final zip = buildZip(good);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    final api = client(server);

    SharedPreferences.setMockInitialValues({'content_version': 2});
    final prefs = await SharedPreferences.getInstance();
    final store = DownloadStore(
      api,
      DownloadService(api, MemoryStorage()),
      prefs: prefs,
    );

    await store.loadManifest();

    expect(store.manifest, isNotNull);
    expect(store.manifest!.translationId, 'tb');
    expect(server.manifestCalls, 1);
  });

  test('manifest audio disimpan ke user DB', () async {
    final good = await fullContentBytes();
    final zip = buildZip(good);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    SharedPreferences.setMockInitialValues({'content_version': 2});
    final prefs = await SharedPreferences.getInstance();
    final api = client(server);
    final store = DownloadStore(
      api,
      DownloadService(api, MemoryStorage()),
      prefs: prefs,
      user: user,
    );

    await store.loadManifest();

    final source = await user.audioSourceFor('tb');
    expect(source, isNotNull);
    expect(source!.audioId, 'tbsuara');
    expect(source.karaokeVersion, 'tbsuara');
  });
}
