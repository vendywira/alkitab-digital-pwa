# Design (ringkas) — unduh + pakai TB otomatis saat pertama dibuka

Tanggal: 2026-11-20
Status: menunggu persetujuan

## Kenapa

Sekarang aplikasi pertama kali jalan pakai `SeedService` (4 kitab, potongan ayat).
Paket ZIP yang diunduh `DownloadService` berhenti di `media/content_v1.db` dan tidak
pernah dipakai, jadi TB penuh tidak pernah aktif. Target: buka aplikasi pertama kali →
TB diunduh otomatis → setelah itu baca 100% offline.

## Tujuan

- Instalasi pertama: unduh `manifest.json` + ZIP, verifikasi SHA-256, jadikan DB aktif.
- Peluncuran berikutnya: buka DB hasil unduhan, tanpa jaringan.
- Ada versi baru di server: unduh di latar belakang, aktif pada peluncuran berikutnya.
- Berlaku sama di Android/iOS/desktop **dan** web.

## Non-goal

- Tidak ada swap DB saat aplikasi sedang berjalan (butuh restart-launch, cukup).
- Tidak ada fallback ke data seed kalau unduhan gagal (diputuskan: tahan + coba lagi).
- Tidak ada endpoint baru, tidak ada perubahan kontrak `docs/backend.md`.

## Pendekatan

**A. File DB unduhan langsung jadi DB drift (dipilih).**
drift_flutter sudah menyediakan pintunya: `DriftWebOptions.initializeDatabase` (web)
dan path `<documents>/<name>.sqlite` (native). Jadi: simpan ZIP → ekstrak `.db` →
serahkan byte-nya ke drift saat membuka DB. Tanpa parsing SQLite, ±40 baris.

**B. Impor baris ke drift (ditolak).** Baca DB unduhan dengan `package:sqlite3` lalu
tulis 31.102 baris ke `ContentDb`. Di web harus menyiapkan VFS IndexedDB + instance
`WasmSqlite3` sendiri (±3x kode), dan hasilnya sama saja dengan A.

**C. Tambah `content.json` di dalam ZIP (ditolak).** Mengubah kontrak paket dan
menyimpan dua representasi data yang bisa berbeda.

## Desain (A)

1. **`lib/core/services/content_package.dart`** (baru)
   - key penyimpanan `content_v<N>.db` (sudah dipakai `DownloadService`).
   - `activePackage(prefs, storage)` → byte DB milik `content_version`, atau `null`.
   - `savePackage(prefs, storage, version, bytes)` → simpan + set `content_version`.
   - `prunePackages(storage, keep)` → hapus paket versi lain.
2. **`lib/core/db/db_manager.dart`**
   - `open(prefs, {Uint8List? package})`; nama DB tetap `alkitab_content_v<version>`.
   - native: tulis `package` ke `<documents>/alkitab_content_v<N>.sqlite` hanya kalau
     file itu belum ada, lalu buka seperti sekarang.
   - web: `initializeDatabase: () async => package` pada `DriftWebOptions`.
   - `SeedService.seedContent` tidak dipanggil lagi (file `seed.dart` dibiarkan, masih
     dipakai test).
3. **`lib/app/boot_gate.dart`** (baru)
   - widget pertama yang di-`runApp`: `FutureBuilder` yang menjalankan
     `bootstrap(prefs, storage)` → `AppDeps`.
   - paket aktif ada → langsung lanjut (progres hanya sesaat).
   - paket aktif tidak ada → tampil layar unduh: progres, pesan galat, tombol
     **Coba lagi**. Tanpa tombol lewati.
   - manifest lebih baru dari paket aktif → unduh di latar belakang setelah aplikasi
     terbuka, paket disimpan, `content_version` diperbarui (aktif saat dibuka ulang).
   - validasi sebelum paket dipakai: 66 baris `books`, >30.000 baris `verses`,
     `PRAGMA integrity_check` bukan hal yang bisa dicek dari drift — cukup hitung baris
     setelah DB terbuka; gagal → hapus paket, kembali ke layar unduh.
4. **`lib/main.dart`**
   - `runApp(BootGate(...))`; pembuatan `AppDeps`/router dipindah ke fungsi
     `buildDeps(manager, prefs)` yang dipanggil setelah unduhan selesai.
5. **`lib/core/services/sync_service.dart`**
   - `checkAndApply` memakai jalur yang sama (`savePackage`); hasil `downloaded`
     berarti "tersimpan, aktif saat aplikasi dibuka ulang". `swapContentVersion` tetap
     dipakai supaya `test/sync_swap_test.dart` tidak berubah.
6. **`android/app/src/main/AndroidManifest.xml`**: tambah `INTERNET`.
   `android:usesCleartextTraffic="true"` hanya di manifest debug (untuk `http://10.0.2.2`).
7. **Backend (1 baris)**: `build_content.py` menulis `PRAGMA user_version = 1` supaya
   drift tidak menjalankan migrasi 0→1 saat DB hasil unduhan dibuka. Lalu rebuild ZIP.

## Keputusan yang saya ambil (bisa Anda koreksi)

- Unduhan pertama memblokir dengan tombol coba lagi, bukan lanjut dengan seed.
- Versi baru tidak di-swap saat aplikasi hidup; aktif pada peluncuran berikutnya.
- `content_version` = versi paket yang aktif, bukan versi terbaru di server.

## Verifikasi

- `flutter test` (termasuk `sync_swap_test.dart`, `content_db_test.dart`).
- `flutter run -d chrome --dart-define=API_BASE=http://127.0.0.1:5000` dengan
  backend jalan: layar unduh → selesai → buka Kejadian 1, Mazmur 119, Wahyu 22:
  `searchVerses` menemukan ayat yang hanya ada di TB penuh (mis. "Kasih" di 1 Kor 13).
- Matikan backend, buka ulang aplikasi: langsung masuk, ayat tetap ada (offline).
- Naikkan backend ke `--version 2`: aplikasi mengunduh di latar belakang, lalu setelah
  dibuka ulang memakai DB v2.
- Android emulator: `--dart-define=API_BASE=http://10.0.2.2:5000`.
