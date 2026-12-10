import 'dart:typed_data';

import 'package:alkitab_pwa/core/services/content_package.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tanpa paket: versi 0 dan null', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(await activeContentVersion(prefs), 0);
    expect(await activePackage(prefs, MemoryStorage()), isNull);
  });

  test('savePackage menaikkan pointer dan bisa dibaca lagi', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final bytes = Uint8List.fromList([1, 2, 3]);

    await savePackage(prefs, storage, 2, bytes);

    expect(await activeContentVersion(prefs), 2);
    expect((await activePackage(prefs, storage))!.toList(), [1, 2, 3]);
    expect(storage.files.containsKey('content_v2.db'), isTrue);
  });

  test('hasActivePackage tidak membaca isi paket', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();

    expect(await hasActivePackage(prefs, storage), isFalse);

    await savePackage(prefs, storage, 2, Uint8List.fromList([1, 2, 3]));

    expect(await hasActivePackage(prefs, storage), isTrue);
  });

  test('pointer tidak turun kalau bukan paket aktif', () async {
    SharedPreferences.setMockInitialValues({'content_version': 5});
    final prefs = await SharedPreferences.getInstance();
    await savePackage(prefs, MemoryStorage(), 4, Uint8List.fromList([9]));
    expect(await activeContentVersion(prefs), 5);
  });

  test('activateVersion tidak menurunkan pointer', () async {
    SharedPreferences.setMockInitialValues({'content_version': 5});
    final prefs = await SharedPreferences.getInstance();
    await activateVersion(prefs, 4);
    expect(await activeContentVersion(prefs), 5);
  });

  test(
    'setActiveVersion menetapkan tepat dan mencatat versi sebelumnya',
    () async {
      SharedPreferences.setMockInitialValues({'content_version': 5});
      final prefs = await SharedPreferences.getInstance();
      await setActiveVersion(prefs, 1);
      expect(await activeContentVersion(prefs), 1);
      expect(prefs.getInt(previousVersionKey), 5);
    },
  );

  test('deletePackage hanya menghapus blob versi itu', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    await savePackage(prefs, storage, 2, Uint8List.fromList([1]));
    await savePackage(prefs, storage, 3, Uint8List.fromList([2]));

    await deletePackage(storage, 2);

    expect(storage.files.containsKey('content_v2.db'), isFalse);
    expect(storage.files.containsKey('content_v3.db'), isTrue);
    expect(await activeContentVersion(prefs), 3);
  });

  test(
    'clearActivePackage menghapus paket dan mengembalikan pointer ke 0',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = MemoryStorage();
      await savePackage(prefs, storage, 3, Uint8List.fromList([7]));

      await clearActivePackage(prefs, storage);

      expect(await activeContentVersion(prefs), 0);
      expect(storage.files.containsKey('content_v3.db'), isFalse);
    },
  );
}
