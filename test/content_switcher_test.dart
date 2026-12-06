import 'dart:io';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/content_package.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'content_bytes.dart';
import 'harness.dart';

Future<Uint8List> _relabel(Uint8List bytes, String id, String abbr) async {
  final dir = await Directory.systemTemp.createTemp('relabel');
  final file = File(p.join(dir.path, 'alkitab_content.db'));
  await file.writeAsBytes(bytes);
  final db = ContentDb(NativeDatabase(file));
  await db.customStatement(
    "UPDATE translations SET id='$id', abbreviation='$abbr', name='$id'",
  );
  await db.close();
  final out = await file.readAsBytes();
  await dir.delete(recursive: true);
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory docs;
  setUp(() async => docs = await useTempDocuments());
  tearDown(() => docs.delete(recursive: true));

  test('ganti terjemahan tanpa unduh ulang dan tanpa reload', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final tbBytes = await fullContentBytes();
    final aytBytes = await _relabel(tbBytes, 'ayt', 'AYT');
    await h.deps.storage.saveFile('content_v4.db', tbBytes);
    await h.deps.storage.saveFile('content_ayt_v1.db', aytBytes);

    const ayt = Manifest(
      translationId: 'ayt',
      translationName: 'Alkitab Yang Terbuka',
      abbreviation: 'AYT',
      version: 1,
      zipUrl: '/api/download/alkitab_ayt_v1.zip',
      zipChecksum: '',
      zipSize: 1,
      dbSchemaVersion: 2,
    );

    expect(await h.deps.switcher.switchTo(ayt), isTrue);
    expect(h.deps.bible.translation, 'AYT');
    expect(h.deps.bible.verses, isNotEmpty);
    final prefs = h.deps.downloads.prefs;
    expect(prefs.getString('content_translation'), 'ayt');
    expect(installedTranslations(prefs)['ayt'], 1);

    const tb = Manifest(
      translationId: 'tb',
      translationName: 'Terjemahan Baru',
      abbreviation: 'TB',
      version: 4,
      zipUrl: '/api/download/alkitab_tb_v4.zip',
      zipChecksum: '',
      zipSize: 1,
      dbSchemaVersion: 2,
    );
    expect(await h.deps.switcher.switchTo(tb), isTrue);
    expect(h.deps.bible.translation, 'TB');
    expect(prefs.getString('content_translation'), 'tb');
    expect(installedTranslations(prefs)['tb'], 4);
  });
}
