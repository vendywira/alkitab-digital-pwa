import 'dart:typed_data';

import 'package:alkitab_pwa/core/db/db_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'content_bytes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('contentDbName memakai prefix pkg', () {
    expect(DbManager.contentDbName(3), 'alkitab_content_pkg3');
  });

  test('paket hanya dibaca saat DB belum ada', () async {
    final docs = await useTempDocuments();
    addTearDown(() => docs.delete(recursive: true));

    final bytes = await seededContentBytes();
    var loads = 0;
    Future<Uint8List?> load() async {
      loads++;
      return bytes;
    }

    final first = await DbManager.openContent(version: 9, packageLoader: load);
    await first.close();
    expect(loads, 1, reason: 'DB pertama kali dibuat dari paket');

    // Peluncuran berikutnya: file DB sudah ada, paket tidak perlu dimuat.
    final second = await DbManager.openContent(version: 9, packageLoader: load);
    await second.close();
    expect(loads, 1);
  });
}
