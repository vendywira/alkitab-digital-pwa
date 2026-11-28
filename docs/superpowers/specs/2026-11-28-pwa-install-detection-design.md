# PWA Install: Deteksi OS dan Sembunyikan Setelah Terpasang

Tanggal: 2026-11-28
Status: Disetujui

## Masalah

Layar onboarding menampilkan tiga pilihan tetap (Web / Android / iPhone) untuk
semua pengguna. Akibatnya:

- Pengguna iOS melihat tombol Android, dan sebaliknya.
- Pengguna desktop melihat tombol install yang tidak relevan.
- Setelah aplikasi terpasang, tombol install tetap ada.
- Pengguna yang dulu memilih "Web" tidak punya jalan untuk memasang aplikasi
  lagi (onboarding hanya tampil sekali).

## Tujuan

1. Deteksi platform (Android / iOS / desktop) dan status terpasang.
2. Tampilkan aksi install yang sesuai: prompt langsung di Android, tutorial di
   iOS, tidak ada tombol install di desktop.
3. Sembunyikan semua tombol install begitu aplikasi terpasang.
4. Tidak ada unduhan ulang setelah terpasang: paket Alkitab dan DB yang sudah
   ada langsung dipakai.

## Non-tujuan

- Deteksi browser spesifik (Chrome vs Firefox) selain lewat ada/tidaknya
  `beforeinstallprompt`.
- Banner install di layar Baca.
- Library/plugin PWA eksternal.

## Perubahan Service

File: `lib/core/services/pwa_install_web.dart`, `pwa_install_stub.dart`
(diekspor lewat `lib/core/services/pwa_install.dart`).

Tambahan API:

```dart
enum PwaPlatform { android, ios, desktop }

PwaPlatform get pwaPlatform;
ValueNotifier<bool> get pwaInstalled;
```

- `pwaPlatform`: `android` bila UA mengandung `android`; `ios` bila UA
  mengandung `iphone`/`ipad`/`ipod`, atau `macintosh` dengan
  `navigator.maxTouchPoints > 1` (iPadOS modern); selain itu `desktop`.
  Cek iOS sebelum android.
- `pwaInstalled`: `ValueNotifier<bool>` yang diisi saat `initPwaInstall()`
  dengan `isStandalone()`, dan diset `true` pada event `appinstalled`.
- `isStandalone()`: `window.matchMedia('(display-mode: standalone)').matches`
  ATAU `navigator.standalone === true` (iOS Safari).
- Stub non-web: `PwaPlatform.desktop`, notifier bernilai `false`.

`canInstall` dan `promptInstall()` tidak berubah. Android tanpa
`beforeinstallprompt` otomatis memakai tutorial lewat fallback.

## Perubahan Onboarding

File: `lib/features/onboarding/onboarding_screen.dart`.

Tiga tile (`open-web`, `install-android`, `install-ios`) diganti satu area aksi
adaptif yang dibungkus `ValueListenableBuilder` pada `pwaInstalled`:

| Platform | Belum terpasang | Sudah terpasang |
|---|---|---|
| iOS | tombol "Pasang di iPhone" → `showInstallGuide(ios: true)` | hanya "Mulai baca" |
| Android | tombol "Pasang aplikasi" → `promptInstall()`; bila `false` → `showInstallGuide(ios: false)` | hanya "Mulai baca" |
| Desktop | hanya "Mulai baca" | hanya "Mulai baca" |

"Mulai baca" selalu ada dan memanggil alur `_finish` yang sudah ada.

`OnboardingScreen` tetap stateless. Tambah parameter opsional `platform` dan
`installed` (tipe `PwaPlatform?` dan `bool?`); `null` berarti baca nilai global.
Tujuannya agar widget test di VM dapat menguji semua cabang tanpa js_interop.

## Perubahan Setelan

File: `lib/features/settings/settings_screen.dart`.

Tambah baris "Pasang aplikasi" dengan ikon yang sesuai platform dan subtitle
singkat. Baris hanya tampil bila `platform != desktop && !installed`, dibungkus
`ValueListenableBuilder` pada `pwaInstalled`, dan hilang otomatis setelah
`appinstalled`. Tap memanggil helper yang sama dengan onboarding. Sama seperti
onboarding, `SettingsScreen` menerima parameter opsional `platform` dan
`installed` agar dapat diuji di VM.

Helper bersama: `lib/features/onboarding/install_action.dart` berisi

```dart
Future<void> installOrGuide(BuildContext context, PwaPlatform platform)
```

- Android: `promptInstall()`, fallback `showInstallGuide(ios: false)`.
- iOS: `showInstallGuide(ios: true)`.
- Desktop: tidak dipanggil.

## Data Setelah Terpasang

PWA Android dan web-app iOS berbagi storage origin yang sama dengan browser:
paket Alkitab dan DB Drift tetap ada. `boot_gate.dart` sudah melewati onboarding
dan langsung membuka `/baca` bila paket tersimpan, serta menandai
`onboarding_done`. Tidak ada perubahan bootstrap.

## Test

- `test/onboarding_test.dart`:
  - Android belum terpasang: tombol "Pasang aplikasi" tampil.
  - iOS belum terpasang: tombol "Pasang di iPhone" tampil dan membuka panduan.
  - Desktop: tidak ada tombol install.
  - Terpasang: tidak ada tombol install di platform mana pun.
- `test/settings_test.dart`:
  - Baris "Pasang aplikasi" tampil untuk Android/iOS belum terpasang.
  - Baris hilang untuk desktop dan saat terpasang.
- Verifikasi: `dart analyze`, `flutter test`.

## Risiko

- `beforeinstallprompt` bisa belum tertangkap saat tombol diketuk; fallback
  tutorial menutup kasus ini.
- Deteksi platform lewat UA bisa berubah di masa depan; iPadOS sudah ditangani
  lewat `maxTouchPoints`.
- `appinstalled` tidak selalu fire di semua browser; `isStandalone()` saat init
  tetap menjadi sumber kebenaran setelah reload.
