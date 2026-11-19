# frontend.md
# MASTER SPEC — FLUTTER PWA (Alkitab)

> INSTRUKSI UNTUK AI:
> File ini adalah aturan wajib untuk semua kode di folder `lib/` (Flutter).
> Baca menyeluruh sebelum menulis kode. Jika ada konflik dengan permintaan user, tanyakan dulu.
> File ini adalah kontrak. Jangan menyimpang tanpa persetujuan.

---

## 1. Identitas Proyek

- Nama: `alkitab_pwa`
- Target: Web (PWA) prioritas; Android & iOS secondary.
- Prinsip: Offline-first. Setelah download, ZERO network untuk baca teks / play media.
- Backend: Flask di `https://api.alkitab-anda.com` — hanya untuk manifest, download, sync.
- Design Tool: FigCraft MCP.
- Design System: Navy blue primary, off-white background. Font Alkitab = serif (Lora/Merriweather), Font UI = sans-serif (Inter/Roboto).

---

## 2. Aturan Keras (Non-Negotiable)

### 2.1 Platform Web
- DILARANG `dart:io`, `File`, `Image.file`, `VideoPlayerController.file`, `open_file`.
- File media diakses sebagai `Uint8List` atau Blob URL via `StorageService`.
- DB via Drift + WASM. File `web/sqlite3.wasm` & `web/drift_worker.js` wajib ada.

### 2.2 State Management
- WAJIB MobX (`@observable`, `@action`, `@computed`).
- DILARANG `setState` untuk state bisnis. Boleh hanya untuk state UI lokal kecil.
- Generate via `dart run build_runner build --delete-conflicting-outputs`.

### 2.3 Network
- `dio` hanya untuk: download ZIP, cek manifest, sync.
- DILARANG request network untuk baca ayat / play audio / play video setelah download.
- DILARANG streaming media jika paket sudah didownload.

### 2.4 Database
- DUA database terpisah:
  - `alkitab_content.db` — read-only, dari server (ZIP).
  - `user_data.db` — writeable, lokal (highlights, bookmarks, settings, sync_log).
- DILARANG menulis ke `alkitab_content.db` saat runtime.
- DILARANG menyentuh `user_data.db` saat sync konten.
- Query ayat wajib lewat index `idx_verses_lookup`. Jangan full-scan.

### 2.5 Design
- Warna, font, spacing WAJIB dari token FigCraft MCP di `lib/app/theme/`.
- DILARANG hardcode warna/ukuran font.
- Validasi visual setelah generate UI.

### 2.6 Library
- DILARANG menambah package baru tanpa persetujuan user.

---

## 3. Library Wajib

| Kebutuhan | Package |
|---|---|
| State | `mobx`, `flutter_mobx` |
| DB | `drift`, `drift_flutter`, `sqlite3_flutter_libs`, `sqlite3` (WASM) |
| Network | `dio` |
| Serialization | `dart_mappable` |
| ZIP | `archive` |
| Checksum | `crypto` |
| Connectivity | `connectivity_plus` |
| Audio | `just_audio` |
| Video | `video_player` |
| Share | `share_plus` |
| Web storage | `idb_shim`, `web` |
| Preferensi | `shared_preferences` |
| File path (mobile) | `path_provider`, `path` |
| Font | `google_fonts` |
| Utility | `intl`, `nb_utils` |

---

## 4. Struktur Folder

Berikut adalah struktur folder wajib untuk proyek Flutter:

- `lib/main.dart`
- `lib/app/routes/`
- `lib/app/theme/` — token dari FigCraft
- `lib/core/db/` — `content_db.dart`, `user_db.dart`, `db_manager.dart`
- `lib/core/network/` — Dio client
- `lib/core/services/` — `download_service.dart`, `storage_service.dart`, `sync_service.dart`, `audio_service.dart`, `video_service.dart`
- `lib/core/parser/` — Parser "yoh 3:16-18"
- `lib/core/utils/`
- `lib/features/onboarding/`
- `lib/features/download_manager/`
- `lib/features/sync/`
- `lib/features/reader/`
- `lib/features/search/`
- `lib/features/audio_player/`
- `lib/features/video_player/`
- `lib/features/settings/`
- `lib/shared/widgets/`

Aturan folder:
- Jangan taruh file fitur di luar `features/<nama>/`.
- Widget reusable lintas fitur → `shared/widgets/`.
- Service lintas fitur → `core/services/`.

---

## 5. Store Wajib (MobX)

| Store | Tanggung jawab |
|---|---|
| `DownloadStore` | Progress ZIP, status per paket, retry |
| `SyncStore` | Cek manifest, swap DB, rollback |
| `BibleStore` | Terjemahan aktif, kitab, pasal, ayat, search |
| `AudioStore` | Playlist, current track, play/pause, seek |
| `VideoStore` | Video aktif, controller lifecycle |
| `SettingsStore` | Font size, tema, toggle auto-update |
| `HighlightStore` | Highlight, catatan, bookmark (via `user_db`) |

Pola standar store:

    class XStore = _XStore with _$XStore;

    abstract class _XStore with Store {
      @observable bool isLoading = false;
      @observable String? error;

      @action
      Future<void> load() async {
        isLoading = true;
        error = null;
        try {
          // ...
        } catch (e) {
          error = e.toString();
        } finally {
          isLoading = false;
        }
      }
    }

---

## 6. Alur First-Run

Langkah-langkah:

1. Cek flag `isContentDownloaded` di SharedPreferences.
2. Jika BELUM:
   - GET /api/manifest.
   - Dialog konfirmasi ukuran.
   - Download ZIP (dio + progress).
   - Verifikasi SHA-256 (crypto). Gagal -> retry max 3x.
   - Ekstrak via archive -> simpan sebagai alkitab_content.db.
   - Set isContentDownloaded = true, simpan content.version.
3. Jika SUDAH: langsung Home/Reader.

Detail `DownloadService`:

    Future<bool> downloadContent(Manifest manifest, {void Function(double)? onProgress}) async {
      final zipBytes = await _dio.get<List<int>>(
        manifest.content.zipUrl,
        options: Options(responseType: ResponseType.bytes),
        onReceiveProgress: (r, t) => onProgress?.call(r / t),
      );
      final bytes = Uint8List.fromList(zipBytes.data!);
      if (!_verifyChecksum(bytes, manifest.content.zipChecksum)) return false;
      await _extractDbFromZip(bytes);
      return true;
    }

---

## 7. Alur Sync

Langkah-langkah:

1. GET /api/manifest.
2. Bandingkan content.version vs local_content_version:
   - Sama -> skip.
   - Server < lokal -> abaikan.
   - Server > lokal -> lanjut.
3. Dialog/banner update.
4. Download ZIP baru + verifikasi checksum.
5. Ekstrak ke path sementara (alkitab_content_v4.db).
6. Validasi: buka Drift read-only, cek schema_version, query sample.
7. Swap atomic:
   - Tutup koneksi lama.
   - Rename lama -> _old.
   - Rename baru -> alkitab_content.db.
   - Buka koneksi baru.
   - Hapus _old.
   - Gagal -> rollback rename.
8. Update local_content_version.
9. Log ke sync_log di user_data.db.

Aturan sync:
- Jangan sentuh `user_data.db`.
- Atomic per translation via transaksi.
- Backup DB lama sampai swap sukses.
- Jalan di background, progress di banner.

---

## 8. Spesifikasi Media

### 8.1 Share Ayat — `share_plus`

    Share.share('Kejadian 1:1 — "Pada mulanya..."');

Gambar: `RepaintBoundary` → bytes → `Share.shareXFiles`.

### 8.2 Audio — `just_audio`

Untuk Web:

    final bytes = await storage.readFile(key);
    final blob = Blob([bytes], 'audio/mpeg');
    final url = URL.createObjectURL(blob);
    await player.setAudioSource(AudioSource.uri(Uri.parse(url)));

### 8.3 Video — `video_player`

Untuk Web:

    final blobUrl = await storage.getMediaUrl(key);
    controller = VideoPlayerController.networkUrl(Uri.parse(blobUrl));

### 8.4 Gambar

Untuk offline:

    Image.memory(bytes);

### 8.5 `StorageService`

Interface wajib:

    abstract class StorageService {
      Future<void> saveFile(String key, Uint8List bytes);
      Future<Uint8List?> readFile(String key);
      Future<void> deleteFile(String key);
      Future<String> getMediaUrl(String key);
      Future<void> rename(String oldKey, String newKey);
    }

- Web → IndexedDB (`idb_shim`).
- Mobile → `path_provider`.

---

## 9. Alur FigCraft MCP → Flutter

1. Ambil konteks desain (node, variabel, style) dari FigCraft.
2. Map ke token di `lib/app/theme/` (jangan hardcode).
3. Ekspor aset ke `assets/`, daftarkan di `pubspec.yaml`.
4. Generate UI.
5. Validasi visual vs screenshot FigCraft:
   - [ ] Layout match
   - [ ] Typography match
   - [ ] Spacing match
   - [ ] Warna match token
   - [ ] Behavior match
6. Update token jika ada variabel baru.

---

## 10. Checklist Sebelum Selesai

- [ ] Tidak ada `dart:io` di kode Web.
- [ ] Tidak ada `Image.file` / `VideoPlayerController.file` di Web.
- [ ] Media pakai Blob URL / `Image.memory`.
- [ ] State pakai MobX (bukan `setState` untuk bisnis).
- [ ] Warna/font dari token FigCraft (bukan hardcode).
- [ ] Network hanya untuk manifest/download/sync.
- [ ] `user_data.db` tidak tersentuh saat sync.
- [ ] Swap DB atomic + rollback.
- [ ] Build sukses: `flutter build web --release --pwa-strategy=offline-first`.

---

## 11. Commands

    flutter pub get
    dart run build_runner build --delete-conflicting-outputs
    dart run flutter_launcher_icons
    flutter build web --release --pwa-strategy=offline-first
    flutter test
    flutter analyze

---

## 12. Prinsip Penutup

> Offline-first bukan opsional. Setelah first-run download, aplikasi harus 100% fungsional tanpa internet.
>
> Sync bukan opsional. Saat server update, aplikasi harus auto-sinkron tanpa merusak data user.
>
> Design = FigCraft. AI tidak boleh improvisasi warna/font/spacing.
>
> Dua DB = wajib. Konten read-only, user writeable, tidak saling ganggu.
>
> File ini adalah kontrak. Jika AI butuh menyimpang, AI harus bertanya dulu.