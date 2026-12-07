@TestOn('vm')
library;

import 'package:alkitab_pwa/app/boot_gate.dart' show BootGate;
import 'package:alkitab_pwa/core/services/app_cache_reset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reloadFreshApp tidak melakukan apa pun di native', () async {
    expect(await reloadFreshApp(), isFalse);
  });

  test('BootGate tersedia untuk dipakai boot', () {
    expect(BootGate, isA<Type>());
  });
}
