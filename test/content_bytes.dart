import 'dart:io';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/seed.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// DB konten kecil (4 kitab seed, 14 ayat) dalam bentuk byte, seperti yang
/// keluar dari ZIP unduhan. Dipakai test yang butuh DB SQLite sungguhan.
Future<Uint8List> seededContentBytes() async {
  final dir = await Directory.systemTemp.createTemp('alkitab_seed');
  final file = File(p.join(dir.path, 'alkitab_content.db'));
  final db = ContentDb(NativeDatabase(file));
  await SeedService.seedContent(db);
  await db.close();
  final bytes = await file.readAsBytes();
  await dir.delete(recursive: true);
  return bytes;
}

Future<Uint8List>? _fullCache;

/// DB yang lolos ambang konten (66 kitab, >= 30.000 ayat).
Future<Uint8List> fullContentBytes() => _fullCache ??= _buildFullContent();

Future<Uint8List> _buildFullContent() async {
  final dir = await Directory.systemTemp.createTemp('alkitab_full');
  final file = File(p.join(dir.path, 'alkitab_content.db'));
  final db = ContentDb(NativeDatabase(file));
  await SeedService.seedContent(db);
  await db.batch((b) => b.insertAll(db.verses, [
        for (var i = 0; i < 31102; i++)
          VersesCompanion.insert(
            id: Value(500000000 + i),
            bookId: 1,
            chapter: 1,
            verse: i + 1,
            verseText: 'ayat $i',
          ),
      ]));
  await db.close();
  final bytes = await file.readAsBytes();
  await dir.delete(recursive: true);
  return bytes;
}

class FakePathProvider extends PathProviderPlatform {
  FakePathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

/// Arahkan `getApplicationDocumentsDirectory()` ke direktori sementara supaya
/// helper native bisa diuji di VM.
Future<Directory> useTempDocuments() async {
  final dir = await Directory.systemTemp.createTemp('alkitab_docs');
  PathProviderPlatform.instance = FakePathProvider(dir.path);
  return dir;
}

List<File> sqliteFiles(Directory dir) => dir
    .listSync()
    .whereType<File>()
    .where((f) => f.path.endsWith('.sqlite'))
    .toList();
