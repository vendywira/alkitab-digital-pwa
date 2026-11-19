# Alkitab PWA

Baca Alkitab offline, catat renungan, sorot ayat. Flutter 3.35, web-first PWA.

## Menjalankan

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d chrome
```

Build produksi:

```bash
flutter build web --release --pwa-strategy=offline-first
```

## Arsitektur

- `lib/app/` — tema/token FigCraft, scope 7 store MobX, router `go_router`.
- `lib/core/db/` — dua Drift DB: `alkitab_content.db` (read-only) dan
  `user_data.db` (writeable). Seed konten contoh saat first-run.
- `lib/core/services/` — storage (IndexedDB/blob URL di web), unduh +
  verifikasi SHA-256, sync pointer versi, audio/video, paket ZIP.
- `lib/features/` — layar per domain: reader, search, notes, bookmarks,
  highlights, settings, onboarding, download, sync, audio, video.

Kontrak lengkap: `docs/frontend.md`. Design: `docs/superpowers/specs/`.

## Verifikasi

```bash
flutter analyze          # 0 error/warning
flutter test             # 30 tes
```

Larangan web (tidak boleh ada di `lib/`): `dart:io`, `File`, `Image.file`,
`VideoPlayerController.file`, `open_file`. Media memakai `Uint8List`/Blob URL.
