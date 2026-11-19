# Alkitab PWA — Flutter App Design

Tanggal: 2026-11-20
Status: menunggu persetujuan

## 1. Maksud

Bangun satu project Flutter (`alkitab_pwa`) dari mockup FigCraft
`alkitab-pwa-mockup.figcraft` (25 frame) yang patuh pada `docs/frontend.md`:
offline-first, dua DB Drift, state MobX, network hanya untuk manifest/download/sync.

Kenapa: mockup adalah kontrak visual; `frontend.md` adalah kontrak arsitektur.
Keduanya harus bertemu di satu basis kode yang bisa dibuild `flutter build web`.

## 2. Tujuan / Non-tujuan

Tujuan
- Project Flutter web-first yang jalan end-to-end dengan data seed lokal.
- Semua layar mockup ada dan bisa dinavigasi (bukan 25 route datar; lihat §6).
- Kontrak keras dipenuhi: tanpa `dart:io`, tanpa `Image.file`, tanpa streaming,
  dua DB terpisah, swap DB atomik, token dari `lib/app/theme/`.

Non-tujuan (pass ini)
- Backend Flask nyata, ZIP asli, akun/sync server.
- Rekaman suara/video nyata (tombol rekam = UI + state, tanpa mikrofon/kamera).
- Migrasi data user antar versi (`migration.json`) — kerangka ada, dipakai nanti.

Media demo: satu WAV pendek dibundel di `assets/media/` agar `just_audio` +
Blob URL benar-benar berbunyi offline. Video memakai poster PNG + layar
`VideoStore`; file MP4 tidak dibuat (tidak ada encoder di mesin ini), jadi
tombol putar video = stub yang jujur, bukan klaim palsu.

Anti-tujuan
- Mock data yang ditanam di widget (harus lewat DB/store).
- Warna/font hardcode di layar.

## 3. Pendekatan yang dipertimbangkan

| # | Pendekatan | Trade-off | Status |
|---|---|---|---|
| A | Skeleton kontrak + semua layar, data seed | Semua jalur (DB→store→UI) nyata sejak awal; butuh seed + service stub | **Dipilih** |
| B | UI dulu, infra belakangan | Cepat lihat visual, tapi UI harus dibongkar saat DB masuk | Ditolak: kerja dua kali |
| C | Infra dulu, UI minimal | Kontrak benar, tapi mockup 25 layar tertunda | Ditolak: hasil tak terlihat |
| D | Full kontrak tanpa seed | App kosong tanpa backend | Ditolak: tidak bisa diverifikasi |

## 4. Arsitektur

```
lib/
  main.dart                     bootstrap: DB, prefs, stores, router
  app/routes/                   GoRouter: shell 4 tab + route modal
  app/theme/                    tokens.dart, app_theme.dart, text_styles.dart
  core/db/                      content_db.dart, user_db.dart, db_manager.dart, seed.dart
  core/network/                 api_client.dart (Dio, manifest+download)
  core/services/                download, storage, sync, audio, video
  core/parser/                  reference_parser.dart  ("yoh 3:16-18")
  core/utils/                   checksum, formatting
  features/<nama>/              screen + widgets + store
  shared/widgets/               nav bar, sheet, card, chip, icon set
```

Alur data: UI → Store (MobX) → Service/Repository → Drift / StorageService.
Tidak ada widget yang menyentuh `Dio` atau DB langsung.

### 4.1 DB

- `alkitab_content.db` (read-only saat runtime): `translations`, `books`, `verses`,
  index `idx_verses_lookup(book_id, chapter, verse)`. Skema persis `docs/backend.md` §5
  (verses: `id INTEGER PK` = book_order*1e6+chapter*1e3+verse, `book_id`, `chapter`,
  `verse`, `text`; books: `id, name, testament, order_no, chapter_count`).
- `user_data.db` (writeable): `highlights`, `notes`, `bookmarks`, `tags`,
  `note_tags`, `attachments`, `settings`, `sync_log`.
- Aturan tulis DB konten: satu-satunya penulisan sah adalah **instalasi** —
  seed saat first-run atau ekstrak ZIP saat download/sync — sebelum koneksi
  read-only dibuka. Setelah itu `ContentDb` hanya mengekspos query SELECT.
- Web: `drift_flutter` + `web/sqlite3.wasm` + `web/drift_worker.js`; native: file di
  `path_provider`.
- Seed: saat `isContentDownloaded` belum true, `SeedService` menulis DB konten
  (Kejadian 1, Mazmur 23, Yohanes 3, Rut 1 — potongan pendek) + contoh catatan/tag,
  lalu set flag. Ini yang membuat app bisa diverifikasi tanpa backend.
- Swap DB (web & native sama): DB diberi nama berversi `alkitab_content_v{N}.db`.
  Download → tulis `..._v{N+1}.db` → buka & validasi (schema_version + query contoh)
  → tulis pointer versi aktif di SharedPreferences (satu operasi atomik) → tutup DB
  lama → hapus file/DB lama. Gagal sebelum pointer = hapus DB baru, versi lama utuh;
  gagal sesudah pointer = pointer dikembalikan. Tidak menyentuh `user_data.db`.
  (Rename file tidak tersedia di IndexedDB, jadi pointer-versi menggantikan rename.)

### 4.2 Store (MobX)

Tepat 7 store sesuai `frontend.md` §5: `DownloadStore`, `SyncStore`, `BibleStore`
(termasuk pencarian ayat), `AudioStore`, `VideoStore`, `SettingsStore`,
`HighlightStore` (highlight + catatan + bookmark + tag, semua lewat `user_data.db`).
Pola `isLoading/error/@action load()` sesuai §5 spec. Tanpa store tambahan.

### 4.3 Media

`StorageService` (IndexedDB via `idb_shim` di web, file di mobile) dengan interface §8.5.
`Image.memory` untuk gambar; audio `just_audio` + Blob URL; video `video_player` +
`networkUrl(blobUrl)`. Tanpa `dart:io` di jalur web.

### 4.4 Network

`ApiClient` hanya `GET /api/manifest` dan `GET /api/download/<zip>`.
Base URL `https://api.alkitab-anda.com`, bisa dioverride via `--dart-define=API_BASE`.
Kegagalan → `error` di store, tombol coba lagi. Tidak ada request per ayat.

## 5. Design token (dari FigCraft)

Palet: primary `#1A237E`, primarySoft `#E7E9F7`, accent `#FFB300`,
bg `#F5F5F5`, surface `#FFFFFF`, text `#212121`, textMuted `#757575`,
textFaint `#9E9E9E`, border `#E0E0E0`, highlight `#FFF3C4`,
darkBg `#121212`, darkSurface `#1E1E1E`, darkBar `#0D1030`.
Tipografi mockup: Inter (judul 28 bold, judul sheet 18 bold, perikop 17 bold,
body 15/150% ayat, body 13, meta 11). Radius 8/12/24, spacing 4/6/8/12/16/24, nav 80.
Semua di `tokens.dart`; `ThemeData` terang & gelap diturunkan dari situ.

**Font offline:** Inter dibundel sebagai variabel TTF di `assets/fonts/`,
didaftarkan di `pubspec.yaml`, dipakai lewat `fontFamily` token. `google_fonts`
tetap ada di dependency (wajib per §3) tapi tidak melakukan fetch runtime —
`GoogleFonts.config.allowRuntimeFetching = false` di bootstrap. Tanpa ini
offline-first gagal di first paint.
**Konflik yang perlu keputusan:** `frontend.md` §1 minta font Alkitab serif
(Lora/Merriweather), mockup memakai Inter untuk teks ayat. **Diputuskan: Inter
mengikuti mockup** (pixel-perfect diprioritaskan). Token `verseFontFamily` tetap
ada, ganti satu baris ke `Lora` bila spec serif menang kemudian.

## 6. Peta layar → route

Shell 4 tab (`/baca`, `/cari`, `/koleksi`, `/setelan`) + route penuh:
`/onboarding`, `/terjemahan`, `/koleksi/catatan`, `/koleksi/catatan/:id`,
`/koleksi/bookmark`, `/koleksi/sorotan`, `/koleksi/tag`, `/unduhan`, `/sinkron`.
Bottom sheet (bukan route): Pilih Ayat (jelajahi/ketik), Aksi Ayat, Bagikan,
Ekspor Paket, Impor Catatan, Lampiran, Sumber Foto, Sumber Video, Audio Pasal,
Kelola Tag. 25 layar mockup terwakili: onboarding; baca 100/125/150/gelap;
pilih ayat (jelajahi, ketik, Rut); aksi ayat; bagikan; terjemahan; catatan
(list, pilih, editor, hapus+undo); bookmark (list, pilih, hasil cari);
sorotan; lampiran; ekspor; impor; cari; setelan; tag; kelola tag; audio pasal;
sumber foto; sumber video.

Ekspor/impor paket (web): `archive` → bytes → Blob URL via `package:web` +
anchor download; impor lewat `<input type=file>` (`package:web`) → bytes →
`archive`. Native: `SharePlus.instance.share(ShareParams(files: [XFile]))` dan
`SharePlus.instance.share` teks — API `Share.share` statis sudah dihapus, jadi
`frontend.md` §8.1 dibaca sebagai perilaku, bukan signature.

## 7. Perilaku yang harus jalan (verifikasi)

- [ ] Onboarding → seed → Baca menampilkan Kejadian 1 dari DB.
- [ ] Slider ukuran 100/125/150 mengubah skala teks ayat dari SettingsStore.
- [ ] Mode gelap mengubah token warna (bukan warna hardcode).
- [ ] Ketuk ayat → sheet aksi; pilih swatch → highlight tersimpan di `user_data.db`;
      bookmark & catatan tersimpan; muncul di Koleksi.
- [ ] Parser "yoh 3:16-18" → Yohanes 3:16–18; tombol buka membaca rentang.
- [ ] Cari teks "terang" mengembalikan ayat + catatan + bookmark.
- [ ] Ekspor paket membuat ZIP dari catatan terpilih; impor membacanya kembali.
- [ ] Font tampil offline (aset bundel, tanpa fetch jaringan).
- [ ] Hapus catatan → snackbar undo 5 detik → pulih.
- [ ] Download/sync gagal offline → pesan jelas, data lokal tetap utuh.
- [ ] `flutter analyze` bersih, `flutter test` lulus (parser + DB + highlight).
- [ ] `flutter build web --release --pwa-strategy=offline-first` sukses.

## 8. Yang diserahkan ke builder

- Daftar ayat seed final (potongan pendek, bukan teks TB penuh).
- Nama ikon: mockup punya 9 komponen ikon vektor; Flutter pakai `Icons.*`
  yang setara (tidak mengekspor SVG) agar tanpa dependency baru.
- Animasi transisi sheet: default Material (bukan spesifikasi mockup).

## 9. Dependency tambahan (butuh persetujuan §2.6)

Wajib agar kode generate & routing jalan; tidak ada di tabel `frontend.md` §3:

| Package | Alasan | Jenis |
|---|---|---|
| `go_router` | 4 tab shell + deep link `/koleksi/catatan/:id`; tanpa ini harus tulis Navigator 2.0 manual | runtime |
| `mobx_codegen` | `dart run build_runner` untuk `_$XStore` (wajib §2.2) | dev |
| `drift_dev` | generator tabel Drift | dev |
| `build_runner` | perintah wajib §11 | dev |
| `flutter_launcher_icons` | perintah wajib §11 | dev |

Alternatif tanpa package baru: Navigator 2.0 manual (+~300 baris) dan
`dart run drift_dev schema` tetap butuh `drift_dev`. Rekomendasi: setujui tabel ini.

Diverifikasi di mesin ini: Flutter 3.35.7, `--pwa-strategy=offline-first` masih
valid (default). `web/sqlite3.wasm` + `web/drift_worker.js` diambil dari paket
`sqlite3`/`drift` saat setup, bukan aset eksternal.
