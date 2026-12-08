import 'package:go_router/go_router.dart';

import '../../features/download_manager/download_screen.dart';
import '../../features/notes/note_editor_screen.dart';
import '../../features/notes/notes_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/reader/commentary_screen.dart';
import '../../features/reader/reader_screen.dart';
import '../../features/reader/verse_link_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/sync/sync_screen.dart';
import 'app_shell.dart';

final _verseLinkRe = RegExp(r'^/ayat/(\d{1,2})/(\d{1,3})/(\d{1,3})$');

/// Kunci SharedPreferences/`localStorage` berisi `<kitab>/<pasal>/<ayat>`
/// yang dititipkan halaman berbagi (`web/s.html`) sebelum redirect.
const String openVerseKey = 'alkitab_open_verse';

/// Lokasi awal dari tautan berbagi (`/#/ayat/<kitab>/<pasal>/<ayat>`), atau
/// `null` kalau bukan tautan ayat.
String? verseLinkLocation(String fragment) =>
    _verseLinkRe.hasMatch(fragment) ? fragment : null;

/// Lokasi dari nilai [openVerseKey], atau `null` kalau tidak valid.
String? verseLinkFromKey(String value) {
  final parts = value.split('/');
  if (parts.length != 3) return null;
  return verseLinkLocation('/ayat/${parts[0]}/${parts[1]}/${parts[2]}');
}

/// Router lengkap: onboarding, 4 tab shell, layar detail.
GoRouter createRouter(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: '/tafsiran/:book/:chapter/:verse',
      builder: (context, state) => CommentaryScreen(
        reference: state.uri.queryParameters['ref'] ?? 'Tafsiran',
        bookId: int.tryParse(state.pathParameters['book'] ?? '') ?? 0,
        chapter: int.tryParse(state.pathParameters['chapter'] ?? '') ?? 0,
        verse: int.tryParse(state.pathParameters['verse'] ?? '') ?? 0,
      ),
    ),
    GoRoute(
      path: '/ayat/:book/:chapter/:verse',
      builder: (context, state) => VerseLinkScreen(
        bookId: int.tryParse(state.pathParameters['book'] ?? '') ?? 0,
        chapter: int.tryParse(state.pathParameters['chapter'] ?? '') ?? 0,
        verse: int.tryParse(state.pathParameters['verse'] ?? '') ?? 0,
      ),
    ),
    ShellRoute(
      builder: (context, state, child) =>
          AppShell(location: state.uri.path, child: child),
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
        verseId: int.tryParse(state.uri.queryParameters['verseId'] ?? '') ?? 0,
        endVerseId: int.tryParse(state.uri.queryParameters['endVerseId'] ?? ''),
        reference: state.uri.queryParameters['ref'],
      ),
    ),
    GoRoute(
      path: '/unduhan',
      builder: (context, state) => const DownloadScreen(),
    ),
    GoRoute(path: '/sinkron', builder: (context, state) => const SyncScreen()),
  ],
);
