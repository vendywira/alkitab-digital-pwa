import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/boot_gate.dart';
import 'app/routes/router.dart';
import 'core/services/pwa_install.dart';
import 'core/services/storage_factory.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  initPwaInstall();

  final prefs = await SharedPreferences.getInstance();
  final storage = DbStorageService();

  runApp(
    BootGate(
      prefs: prefs,
      storage: storage,
      onDeps: (deps) {
        final onboardingDone = prefs.getBool('onboarding_done') ?? false;
        final pending = prefs.getString(openVerseKey);
        if (pending != null) unawaited(prefs.remove(openVerseKey));
        final link =
            (pending == null ? null : verseLinkFromKey(pending)) ??
            verseLinkLocation(Uri.base.fragment);
        runApp(
          AlkitabApp(
            deps: deps,
            router: createRouter(
              link ?? (onboardingDone ? '/baca' : '/onboarding'),
            ),
          ),
        );
      },
    ),
  );
}
