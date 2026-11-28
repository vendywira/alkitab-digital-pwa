import 'dart:typed_data';

import 'package:alkitab_pwa/app/boot_gate.dart';
import 'package:alkitab_pwa/core/services/content_package.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  test('onboarding tampil saat paket Alkitab belum ada', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    expect(await shouldShowOnboarding(prefs, MemoryStorage()), isTrue);
  });

  test('onboarding dilewati bila paket Alkitab sudah tersimpan', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    await storage.saveFile(packageKey(7), Uint8List.fromList([1, 2, 3]));
    await prefs.setInt(contentVersionKey, 7);

    expect(await shouldShowOnboarding(prefs, storage), isFalse);
  });

  test('onboarding tidak tampil bila flag selesai sudah ada', () async {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    final prefs = await SharedPreferences.getInstance();

    expect(await shouldShowOnboarding(prefs, MemoryStorage()), isFalse);
  });
}
