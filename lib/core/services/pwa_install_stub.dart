import 'package:flutter/foundation.dart';

enum PwaPlatform { android, ios, desktop }

/// Di luar web selalu desktop; tidak ada instalasi browser.
PwaPlatform get pwaPlatform => PwaPlatform.desktop;

/// Tidak pernah terpasang di luar web.
final ValueNotifier<bool> pwaInstalled = ValueNotifier<bool>(false);

bool get canInstall => false;

void initPwaInstall() {}

Future<bool> promptInstall() async => false;
