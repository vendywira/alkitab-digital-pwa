import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import 'scope.dart';
import 'theme/tokens.dart';

class AlkitabApp extends StatelessWidget {
  const AlkitabApp({required this.deps, required this.router, super.key});

  final AppDeps deps;
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) => MaterialApp.router(
        title: 'Alkitab Digital',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: deps.settings.darkMode ? ThemeMode.dark : ThemeMode.light,
        routerConfig: router,
        builder: (context, child) => AppScope(
          bible: deps.bible,
          highlights: deps.highlights,
          settings: deps.settings,
          downloads: deps.downloads,
          sync: deps.sync,
          audio: deps.audio,
          video: deps.video,
          storage: deps.storage,
          audioService: deps.audioService,
          switcher: deps.switcher,
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: deps.settings.textScale,
            maxScaleFactor: deps.settings.textScale,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
