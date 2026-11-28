import 'package:alkitab_pwa/core/services/pwa_install.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('di luar web: desktop, belum terpasang, tanpa prompt', () async {
    expect(pwaPlatform, PwaPlatform.desktop);
    expect(pwaInstalled.value, isFalse);
    expect(canInstall, isFalse);
    expect(await promptInstall(), isFalse);
  });
}
