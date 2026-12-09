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

/// Kitab boleh slug (`yoh`, `mzm`, `1sa`) atau nomor kanonik lama (43).
/// Ayat boleh rentang: `/ayat/kej/1/1-3`.
final _verseLinkRe = RegExp(
  r'^/ayat/([a-z0-9]{1,10})/(\d{1,3})/(\d{1,3})(?:-(\d{1,3}))?$',
);

/// Kunci SharedPreferences/`localStorage` berisi `<kitab>/<pasal>/<ayat>`
/// yang dititipkan halaman berbagi (`web/s.html`) sebelum redirect.
const String openVerseKey = 'alkitab_open_verse';

/// Lokasi awal dari tautan berbagi (`/#/ayat/<kitab>/<pasal>/<ayat>`), atau
/// `null` kalau bukan tautan ayat. Nomor kitab di luar 1–66 ditolak.
String? verseLinkLocation(String fragment) {
  final match = _verseLinkRe.firstMatch(fragment);
  if (match == null) return null;
  final book = int.tryParse(match.group(1) ?? '');
  if (book != null && (book < 1 || book > 66)) return null;
  final start = int.parse(match.group(3)!);
  final end = match.group(4) == null ? null : int.parse(match.group(4)!);
  // Rentang terbalik atau kosong ditolak, bukan dibuka setengah benar.
  if (start < 1 || (end != null && end < start)) return null;
  return fragment;
}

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
        // Rentang dari multi-pilih ayat di layar Baca.
        endVerse: int.tryParse(state.uri.queryParameters['end'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/ayat/:book/:chapter/:verse',
      builder: (context, state) {
        final span = (state.pathParameters['verse'] ?? '').split('-');
        return VerseLinkScreen(
          book: state.pathParameters['book'] ?? '',
          chapter: int.tryParse(state.pathParameters['chapter'] ?? '') ?? 0,
          verse: int.tryParse(span.first) ?? 0,
          endVerse: span.length > 1 ? int.tryParse(span[1]) : null,
        );
      },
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
