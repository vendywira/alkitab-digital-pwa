import 'dart:convert';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/services/download_service.dart';
import 'package:alkitab_pwa/core/services/sync_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('checksum salah ditolak', () {
    final bytes = Uint8List.fromList(utf8.encode('isi paket'));
    expect(verifyChecksum(bytes, 'sha256:deadbeef'), isFalse);
    expect(verifyChecksum(bytes, 'sha256:${sha256.convert(bytes)}'), isTrue);
  });

  test('swap pointer hanya naik setelah validasi', () async {
    SharedPreferences.setMockInitialValues({'content_version': 3});
    final prefs = await SharedPreferences.getInstance();

    final rejected = await swapContentVersion(
      prefs,
      candidate: 4,
      validate: (_) async => false,
    );
    expect(rejected, isFalse);
    expect(prefs.getInt('content_version'), 3);

    final accepted = await swapContentVersion(
      prefs,
      candidate: 4,
      validate: (_) async => true,
    );
    expect(accepted, isTrue);
    expect(prefs.getInt('content_version'), 4);
  });

  test('versi lebih lama tidak menurunkan pointer', () async {
    SharedPreferences.setMockInitialValues({'content_version': 5});
    final prefs = await SharedPreferences.getInstance();
    final ok = await swapContentVersion(
      prefs,
      candidate: 4,
      validate: (_) async => true,
    );
    expect(ok, isFalse);
    expect(prefs.getInt('content_version'), 5);
  });
}
