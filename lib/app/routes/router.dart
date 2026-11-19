import 'package:go_router/go_router.dart';

import '../../features/bookmarks/bookmarks_screen.dart';
import '../../features/download_manager/download_screen.dart';
import '../../features/highlights/highlights_screen.dart';
import '../../features/notes/note_editor_screen.dart';
import '../../features/notes/notes_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/reader/reader_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/sync/sync_screen.dart';
import 'app_shell.dart';

/// Router lengkap: onboarding, 4 tab shell, layar detail.
GoRouter createRouter(String initialLocation) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const OnboardingScreen(),
        ),
        ShellRoute(
          builder: (context, state, child) => AppShell(
            location: state.uri.path,
            child: child,
          ),
          routes: [
            GoRoute(
              path: '/baca',
              builder: (context, state) => const ReaderScreen(),
            ),
            GoRoute(
              path: '/cari',
              builder: (context, state) => const SearchScreen(),
            ),
            GoRoute(
              path: '/koleksi',
              builder: (context, state) => const CollectionsScreen(),
            ),
            GoRoute(
              path: '/setelan',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
        GoRoute(
          path: '/catatan/:id',
          builder: (context, state) => NoteEditorScreen(
            noteId: int.tryParse(state.pathParameters['id'] ?? ''),
            verseId: int.tryParse(state.uri.queryParameters['verseId'] ?? '') ??
                1001001,
            reference: state.uri.queryParameters['ref'],
          ),
        ),
        GoRoute(
          path: '/bookmark',
          builder: (context, state) => const BookmarksScreen(),
        ),
        GoRoute(
          path: '/sorotan',
          builder: (context, state) => const HighlightsScreen(),
        ),
        GoRoute(
          path: '/unduhan',
          builder: (context, state) => const DownloadScreen(),
        ),
        GoRoute(
          path: '/sinkron',
          builder: (context, state) => const SyncScreen(),
        ),
      ],
    );
