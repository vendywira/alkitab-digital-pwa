import 'package:flutter/material.dart';

import '../../core/services/pwa_install.dart';
import 'install_guide_sheet.dart';

/// Android: prompt bawaan browser, fallback panduan manual.
/// iOS: selalu panduan manual (tidak ada prompt API).
Future<void> installOrGuide(BuildContext context, PwaPlatform platform) async {
  if (platform == PwaPlatform.android) {
    if (await promptInstall()) return;
    if (!context.mounted) return;
    await showInstallGuide(context, ios: false);
    return;
  }
  if (platform == PwaPlatform.ios) {
    await showInstallGuide(context, ios: true);
  }
}
