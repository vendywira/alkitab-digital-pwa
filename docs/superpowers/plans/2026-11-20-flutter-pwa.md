# Alkitab PWA Flutter — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans. Steps use `- [ ]`.

**Goal:** Satu project Flutter `alkitab_pwa` yang mengimplementasikan 25 layar
mockup FigCraft di atas kontrak `docs/frontend.md` (Drift 2 DB, MobX, offline-first).

**Architecture:** UI → 7 store MobX → service/repository → Drift / StorageService.
Konten dari DB lokal (seed saat first-run); network hanya manifest/download/sync.

**Tech Stack:** Flutter 3.35.7, MobX, Drift (+WASM web), Dio, archive, crypto,
just_audio, video_player, package:web, idb_shim, go_router, google_fonts (offline).

**Spec:** `docs/superpowers/specs/2026-11-20-flutter-pwa-design.md`
**Mockup:** `alkitab-pwa-mockup.figcraft` (teks/nilai sudah diekstrak di plan ini)

## Global Constraints

- Dilarang `dart:io`, `File`, `Image.file`, `VideoPlayerController.file`, `open_file`.
- Media web = `Uint8List` / Blob URL lewat `StorageService`.
- `alkitab_content.db` read-only saat runtime; hanya ditulis saat instalasi (seed/ZIP).
- `user_data.db` tidak disentuh saat sync; swap konten pakai pointer versi.
- Query ayat wajib lewat `idx_verses_lookup`; dilarang full scan.
- Warna/font/radius/spacing hanya dari `lib/app/theme/tokens.dart`.
- Versi paket: `go_router`, `mobx_codegen`, `drift_dev`, `build_runner`,
  `flutter_launcher_icons` (disetujui). Tidak ada paket lain.
- Teks UI persis mockup (Indonesia), bukan karangan.

## Review Focus

1. `yoh 3:16-18` / `1kor 13:4` / `Kej 1:1-5` / `mzm 23` / input sampah → parser
   tidak boleh crash; yang tak dikenal mengembalikan null.
2. Ayat terakhir pasal (mis. Kejadian 1:31) → rentang tidak melewati batas pasal.
3. Delete catatan → undo 5 detik → semua tag/attachment kembali.
4. Swap DB gagal di tengah → versi lama tetap terbuka, `user_data.db` utuh.
5. Offline total (network mati) → app tetap membuka reader dari DB seed.

---

### Task 1: Scaffold + tema + font offline

**Files:** `pubspec.yaml`, `lib/main.dart`, `lib/app/theme/tokens.dart`,
`lib/app/theme/app_theme.dart`, `assets/fonts/Inter.ttf`, `web/sqlite3.wasm`,
`web/drift_worker.js`, `test/theme_test.dart`

**Interfaces:**
- Produces: `AppTokens` (kelas `const`), `AppTheme.light()`, `AppTheme.dark()`,
  `AppText.verse(context)`.

- [ ] `flutter create . --project-name alkitab_pwa --platforms=web,android,ios`
- [ ] Tambah dependency persis tabel §3 + §9; `dart pub add` per paket.
- [ ] Salin `Inter.ttf` (variabel) ke `assets/fonts/`, daftarkan `fonts: Inter`.
- [ ] Ambil `sqlite3.wasm` + `drift_worker.js` dari paket (`dart run drift_dev`/
      `sqlite3` release) ke `web/`.
- [ ] Tulis `tokens.dart` dengan nilai mockup: primary `#1A237E`, primarySoft
      `#E7E9F7`, accent `#FFB300`, bg `#F5F5F5`, surface `#FFFFFF`, text
      `#212121`, muted `#757575`, faint `#9E9E9E`, border `#E0E0E0`,
      highlight `#FFF3C4`, darkBg `#121212`, darkSurface `#1E1E1E`,
      darkBar `#0D1030`; radius 8/12/24; space 4/6/8/12/16/24; nav 80.
- [ ] `test/theme_test.dart`: light `scaffoldBackgroundColor == #F5F5F5`,
      `primary == #1A237E`, dark bg `#121212`, `fontFamily == 'Inter'`.
- [ ] Jalankan `flutter test test/theme_test.dart` → PASS.
- [ ] `git init && git add -A && git commit -m "chore: scaffold, theme tokens, offline fonts"`

### Task 2: Parser referensi

**Files:** `lib/core/parser/reference_parser.dart`, `lib/core/parser/book_aliases.dart`,
`test/reference_parser_test.dart`

**Interfaces:**
- Produces:
  `class VerseRef { final String bookQuery; final int chapter; final int startVerse; final int endVerse; }`
  `VerseRef? parseReference(String input)` — `endVerse == startVerse` bila tunggal,
  `null` bila tak valid. `String formatReference(String bookName, VerseRef r)`
  menghasilkan `Yohanes 3:16–18` (en dash untuk rentang).

- [ ] Tulis test: `parseReference('yoh 3:16-18')` → bookQuery `yoh`, 3, 16, 18;
      `'Kej 1:1'` → 1,1,1; `'mzm 23'` → 23,1,last? (tanpa ayat → start 1,
      end 0 berarti "seluruh pasal"); `'1kor 13:4-7'`; `'hello'` → null;
      `''` → null; `'yoh 3:18-16'` → null.
- [ ] Run → FAIL (belum ada).
- [ ] Implementasi regex: `^(\d?\s?[a-zA-Z]+)\.?\s+(\d+)(?::(\d+)(?:-(\d+))?)?$`
      setelah normalisasi spasi; alias resolusi di `book_aliases.dart`
      (66 kitab; minimal alias mockup: kej, kel, im, bil, ul, yos, hak, rut,
      mzm, yoh, 1kor).
- [ ] Run → PASS.
- [ ] Commit `feat: reference parser`.

### Task 3: Content DB + seed + BibleStore

**Files:** `lib/core/db/content_db.dart`, `lib/core/db/seed.dart`,
`lib/core/utils/verse_id.dart`, `lib/features/reader/bible_store.dart`,
`test/content_db_test.dart`

**Interfaces:**
- Produces: `int verseId(int bookOrder, int chapter, int verse)`;
  `ContentDb` dengan `Future<List<VerseRow>> verses(int bookId, int chapter)`,
  `Future<List<BookRow>> books()`, `Future<List<VerseRow>> searchVerses(String q)`,
  `Future<String?> translationName()`. `SeedService.ensureSeeded(ContentDb, UserDb)`.
- Consumes: `AppTokens` tidak dipakai di sini.

- [ ] Test: seed DB in-memory → `verses(1,1)` mengembalikan 5 ayat dengan teks
      mockup; `verseId(1,1,1) == 1001001`; query `terang` mengembalikan ≥3 ayat;
      `books()` punya Kejadian/Mazmur/Yohanes/Rut.
- [ ] Run → FAIL.
- [ ] Implementasi tabel Drift sesuai `docs/backend.md` §5 + `@TableIndex`
      `idx_verses_lookup` pada `(book_id, chapter, verse)`.
- [ ] Seed ayat: Kejadian 1:1–5, Mazmur 23:1–3, Yohanes 3:16–18, Rut 1:1–3
      (teks persis mockup untuk Kej 1:1–5; sisanya potongan pendek).
- [ ] Run → PASS. Commit `feat: content db + seed`.

### Task 4: User DB + HighlightStore + undo

**Files:** `lib/core/db/user_db.dart`, `lib/features/reader/highlight_store.dart`,
`test/highlight_store_test.dart`

**Interfaces:**
- Produces: `UserDb` CRUD: `upsertHighlight(verseId,color)`,
  `deleteHighlight(verseId)`, `saveNote(NoteDraft)`, `deleteNotes(List<int>)`,
  `restoreNotes(List<NoteDraft>)`, `toggleBookmark(verseId)`,
  `tags()/createTag(name)/linkTags(noteId,tagIds)`, `logSync(SyncLogRow)`.
  `HighlightStore` (@observable) memuat `notes`, `bookmarks`, `highlights`,
  `tags`; `Future<void> deleteSelected()` + `Future<void> undoDelete()`.
- Consumes: `verseId`, DB rows dari Task 3.

- [ ] Test: simpan catatan + 2 tag → `notes.length == 1`; `deleteSelected()`
      → 0 catatan; `undoDelete()` → 1 catatan, 2 tag kembali; highlight
      tersimpan lalu `deleteHighlight` hilang.
- [ ] Run → FAIL.
- [ ] Implementasi skema user: `highlights(verse_id PK, color, updated_at)`,
      `notes(id PK auto, verse_id, body, created_at, updated_at, imported_from)`,
      `bookmarks(verse_id PK, created_at)`, `tags(id PK, name UNIQUE)`,
      `note_tags(note_id, tag_id)`, `attachments(id, note_id, kind, storage_key,
      bytes_size, duration_ms)`, `settings(key PK, value)`, `sync_log(...)`.
- [ ] Run → PASS. Commit `feat: user db, highlights, notes, undo`.

### Task 5: Services (storage, network, download, sync, audio, video)

**Files:** `lib/core/services/storage_service.dart` (+`_web.dart`,`_native.dart`),
`lib/core/network/api_client.dart`, `lib/core/services/download_service.dart`,
`lib/core/services/sync_service.dart`, `lib/core/services/audio_service.dart`,
`lib/core/services/video_service.dart`, `test/download_checksum_test.dart`,
`test/sync_swap_test.dart`

**Interfaces:**
- Produces: `StorageService` interface §8.5; `ApiClient.manifest()` →
  `Manifest`; `DownloadService.downloadContent(Manifest, {onProgress}) → bool`
  (verifikasi SHA-256, retry maks 3); `SyncService.checkAndApply({onProgress})`
  → `SyncResult.updated|upToDate|failed`; `AudioService.playPcmBytes/playAsset`,
  `VideoService.controllerFor(blobUrl)`.
- Consumes: `UserDb.logSync`, `ContentDb` open/close, `SettingsStore` prefs.

- [ ] Test checksum: bytes tetap + checksum salah → `false`, tidak menulis DB;
      checksum benar → `true`.
- [ ] Test swap: pointer versi `3`, kandidat `4` valid → pointer `4`;
      kandidat invalid → pointer tetap `3` dan DB lama masih bisa dibuka.
- [ ] Run → FAIL.
- [ ] Implementasi Dio (`GET /api/manifest`, `/api/download/...`, base
      `https://api.alkitab-anda.com`, override `--dart-define=API_BASE`);
      storage web pakai `idb_shim` (key → `Uint8List`), native `path_provider`;
      `getMediaUrl` web bikin Blob URL via `package:web`.
- [ ] Run → PASS. Commit `feat: services, checksum, atomic sync pointer`.

### Task 6: Shared widgets + router shell

**Files:** `lib/app/routes/router.dart`, `lib/main.dart`,
`lib/shared/widgets/app_bar.dart`, `bottom_nav.dart`, `sheet.dart`,
`verse_row.dart`, `note_card.dart`, `tag_chip.dart`, `empty_state.dart`,
`test/nav_shell_test.dart`

**Interfaces:**
- Produces: `AppShell` (4 tab: Baca/Cari/Koleksi/Setelan) dengan
  `AppBottomNav(active)`, `ShowSheet(child)` (radius 24 atas, handle 40×4),
  `VerseRow(number, text, highlighted, selected, onTap)`,
  `NoteCard(note, tags, selected, onTap, onLongPress)`.
- Consumes: `AppTokens`, `AppTheme`, stores dari Task 3–5.

- [ ] Test: pump `AppShell` → 4 label `Baca`, `Cari`, `Koleksi`, `Setelan`
      ada; tap `Cari` → route `/cari`.
- [ ] Run → FAIL.
- [ ] Implementasi `go_router` + `MultiProvider` store; bootstrap async:
      `GoogleFonts.config.allowRuntimeFetching = false` → buka DB → seed →
      `isContentDownloaded` → `/onboarding` bila belum, `/baca` bila sudah.
- [ ] Run → PASS. Commit `feat: app shell, widgets, bootstrap`.

### Task 7: Reader + sheet aksi/share

**Files:** `lib/features/reader/reader_screen.dart`, `verse_list.dart`,
`action_sheet.dart`, `share_sheet.dart`, `lib/features/audio_player/audio_sheet.dart`,
`lib/features/download_manager/download_screen.dart`,
`lib/features/onboarding/onboarding_screen.dart`, `test/reader_test.dart`

**Interfaces:**
- Consumes: `BibleStore.chapter(bookId, chapter)`, `HighlightStore`,
  `SettingsStore.textScale` (1.0/1.25/1.5), `AudioService`.
- Produces: `ReaderScreen` menampilkan app bar (Kejadian 1 + chip TB),
  perikop header, ayat 1–5; tap ayat → `ActionSheet`.
- Copy: app bar `Kejadian 1`; perikop `Allah menciptakan langit dan bumi`;
  zoom hint `Demo: tarik chip, bukan cubit`; label tab persis mockup.
- Perilaku: zoom chip cycle 100→125→150; highlight `#FFF3C4` (light) /
  `#FFB300` @20% (dark); `×` tutup; sheet aksi: swatch 4, Bookmark, Catatan,
  Bagikan, Dengar; share sheet: kartu + Latar Navy/Senja/Alam/Gelap, WhatsApp,
  Instagram Story, Salin Teks.

- [ ] Test: pump reader dengan store seed → teks `Pada mulanya Allah menciptakan
      langit dan bumi.` tampil; tap ayat 3 → sheet berisi `Kejadian 1:3` dan
      `Bookmark`; tap swatch → `HighlightStore` punya 1 highlight.
- [ ] Run → FAIL → implementasi → PASS.
- [ ] Commit `feat: reader, verse actions, share sheet`.

### Task 8: Pilih Ayat + Cari + Terjemahan

**Files:** `lib/features/reader/reference_picker_sheet.dart`,
`lib/features/search/search_screen.dart`, `search_store` bagian `BibleStore`,
`lib/features/settings/translation_sheet.dart`, `test/reference_picker_test.dart`

**Interfaces:**
- Consumes: `parseReference`, `BibleStore.search(query)`.
- Produces: sheet dua mode `Jelajahi`/`Ketik`; grid Kitab/Pasal/Ayat;
  tombol `Buka Kejadian 1:3`; hasil cari 3 seksi (Ayat/Catatan/Bookmark)
  dengan sorotan kata; daftar terjemahan TB tersedia, BIS/NKJV unduh,
  TSI 45%.
- Copy: `Ketik Ayat`, `yoh 3:16-18`, `Yohanes 3:16–18`, `3 ayat`,
  `Cari`, `3 hasil untuk “terang”`.

- [ ] Test: ketik `yoh 3:16-18` → tampil `Yohanes 3:16–18` + `3 ayat`;
      ketik `xyz` → tombol buka disabled; cari `terang` → seksi `Ayat`,
      `Catatan`, `Bookmark` ada.
- [ ] Run → FAIL → implementasi → PASS.
- [ ] Commit `feat: reference picker, search, translations`.

### Task 9: Koleksi (catatan, bookmark, sorotan, tag, lampiran, impor/ekspor)

**Files:** `lib/features/notes/notes_screen.dart`, `note_editor_screen.dart`,
`attachment_sheet.dart`, `media_source_sheets.dart`, `export_sheet.dart`,
`import_sheet.dart`, `tag_sheet.dart`, `manage_tags_sheet.dart`,
`lib/features/bookmarks/bookmarks_screen.dart`,
`lib/features/highlights/highlights_screen.dart`,
`lib/core/services/package_service.dart`, `test/notes_flow_test.dart`

**Interfaces:**
- Consumes: `HighlightStore`, `StorageService`, `archive`, `SharePlus`.
- Produces: tab `Catatan/Bookmark/Sorotan`, pencarian + chip tag, mode pilih
  (tekan lama → bar `2 dipilih` dengan Ekspor/Tag/Hapus), editor dengan
  toolbar B/I/U/•/❝ + tag + media (voice card, foto, video),
  `buildPackageBytes(noteIds) → Uint8List`, `importPackageBytes(bytes)`.
- Copy: `Catatan Saya`, `Impor`, `Tekan lama kartu untuk memilih`,
  `Tersimpan offline · 12 MB · TB`, `2 catatan dihapus` / `Urungkan`,
  `Kelola Tag`, `Berlaku untuk 2 item`.

- [ ] Test: buka catatan → edit body → tersimpan di `user_data.db`;
      pilih 2 catatan → hapus → snackbar → `undoDelete()` → 2 kembali;
      `buildPackageBytes([1,2])` menghasilkan ZIP berisi `catatan.json`.
- [ ] Run → FAIL → implementasi (editor: `TextField` multiline, toolbar toggle
      bold/italic/underline via `TextStyle`, media tile dari storage) → PASS.
- [ ] Commit `feat: collections, notes editor, zip export/import`.

### Task 10: Setelan + onboarding + audio + foto/video source

**Files:** `lib/features/settings/settings_screen.dart`,
`lib/features/settings/settings_store.dart`,
`lib/features/onboarding/onboarding_screen.dart`,
`lib/features/audio_player/audio_sheet.dart`,
`lib/features/video_player/video_sheet.dart`,
`lib/features/download_manager/download_screen.dart`,
`lib/features/sync/sync_screen.dart`, `assets/media/demo.wav`,
`test/settings_test.dart`

**Interfaces:**
- Produces: baris `Terjemahan default`, `Unduhan offline`, `Tentang Alkitab`,
  `Mode gelap` (toggle), `Kelola tag`, `Ukuran teks` (100/125/150);
  catatan kaki `Tersimpan offline · tanpa akun`; onboarding persis mockup
  (`Selamat datang di Alkitab`, 3 poin, `Mulai Membaca`).
- Audio sheet: `Kejadian 1 · TB · 8:45`, `03:12/08:45`, `-15`, `+15`, `1×`,
  `Unduh audio · 4,2 MB`; memutar `assets/media/demo.wav` via Blob URL.
- Foto/Video source sheet: Kamera/Galeri, Rekam video/Batal (stub aksi jelas).

- [ ] Test: toggle `Mode gelap` → `SettingsStore.darkMode == true` dan
      `MaterialApp.themeMode == ThemeMode.dark`; pilih 150 → `textScale == 1.5`.
- [ ] Run → FAIL → implementasi → PASS.
- [ ] Commit `feat: settings, onboarding, audio, media sources`.

### Task 11: Verifikasi akhir + PWA

**Files:** `test/smoke_test.dart`, `web/manifest.json`, `web/index.html`,
`README.md`

- [ ] `flutter analyze` → 0 error/warning.
- [ ] `flutter test` → semua lulus (parser, DB, store, widget).
- [ ] Grep larangan: `grep -rn "dart:io\|Image.file\|VideoPlayerController.file\|open_file" lib/` → kosong.
- [ ] `flutter build web --release --pwa-strategy=offline-first` → sukses,
      `build/web/main.dart.js` + service worker ada.
- [ ] `flutter build apk --debug` → sukses (mobile secondary).
- [ ] Commit `chore: verification, PWA manifest`.

## Self-Review

- Spec §2.1 web: Task 5 storage web + Task 11 grep. §2.2 MobX: Task 3/4/6/10.
  §2.3 network: hanya Task 5. §2.4 dua DB: Task 3/4/5. §2.5 token: Task 1/6.
  §2.6 paket: tabel §9 disetujui. §5 store: tepat 7 (Task 3/4/5/6/10).
  §6 first-run: Task 6/10. §7 sync: Task 5. §8 media: Task 5/7/9/10.
  §9 FigCraft→token: Task 1. §10 checklist: Task 11.
- Interface konsisten: `verseId`, `parseReference`, `HighlightStore.deleteSelected/
  undoDelete`, `buildPackageBytes` dipakai lintas task.
- Layar mockup 25: Task 7 (onboarding, baca, aksi, bagikan), 8 (pilih jelajahi/
  ketik, cari, terjemahan), 9 (catatan list/pilih/editor/hapus, bookmark
  list/pilih/cari, sorotan, lampiran, ekspor, impor, tag, kelola tag),
  10 (setelan, audio, foto, video).
