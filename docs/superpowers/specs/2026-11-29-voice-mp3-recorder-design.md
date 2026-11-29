# Desain: Perekam Suara PCM → MP3

Tanggal: 2026-11-29
Status: menunggu review

## Masalah

Pemutar rekaman catatan suara tidak konsisten saat seek dan play:

- setelah seek, audio sunyi atau tidak mau play;
- saat replay, posisi tidak bergerak lalu lompat ke akhir rekaman.

Akar masalah bukan di layer pemutar, melainkan di format hasil rekaman.
`MediaRecorder` menulis WebM live tanpa `Duration` yang benar. `patchWebmDuration`
(`lib/core/services/webm_duration.dart`) membatalkan diri bila file memiliki
`SeekHead`/`Cues` (`return null`), dan MediaRecorder Chrome hampir selalu menulis
`SeekHead`. Akibatnya `seekable` milik elemen audio tetap kosong; angka durasi di
UI hanya berasal dari wall-clock, bukan dari media.

Mengganti perekam dengan aplikasi perekam bawaan device tidak mungkin dari PWA:
sandbox browser tidak bisa membuka UI sistem lalu mengembalikan file rekaman.

## Tujuan

- Rekaman baru selalu punya durasi dan seek yang akurat di semua browser target.
- Ukuran file kecil (puluhan menit tetap wajar di IndexedDB).
- Format hasil dapat diputar juga saat aplikasi native dibuat nanti.

## Bukan tujuan

- Mengubah jalur rekam video (tetap `MediaRecorder`).
- Mengkonversi rekaman WebM lama yang sudah tersimpan.
- Menambah pilihan format di UI.

## Keputusan format

MP3 CBR, mono, **48 kbps**. `AudioContext` dibuat pada 48 kHz bila didukung;
LAME menurunkan sample rate output ke 32 kHz pada bitrate ini (memadai untuk
suara). Perkiraan ukuran 0,36 MB/menit (30 menit ≈ 11 MB).

MP3 dipilih karena:

- punya frame header dan bitrate konstan → browser menghitung durasi dan
  melakukan seek tanpa indeks tambahan;
- didukung native iOS/Android;
- jauh lebih kecil dari WAV (1,9 MB/menit) tanpa encoder native khusus.

Encoder: `lamejs` (port LAME, JS murni, ~250 KB, lisensi LGPL-3.0). Disajikan
sebagai file terpisah `web/vendor/lame.min.js` agar kewajiban LGPL terpenuhi
(source tersedia, bukan hasil bundle tertutup). Encoding berjalan di Web Worker,
bukan main thread.

## Arsitektur

```
getUserMedia (audio mono)
   └─ AudioContext + AudioWorkletNode  (web/voice/pcm-worklet.js)
        └─ Float32 per blok ──(transfer)──> Web Worker (web/voice/mp3-worker.js)
             └─ lamejs encode inkremental 1152 sample/frame
                  └─ potongan MP3 ──> Blob saat stop
```

Encoding dilakukan **selama** rekaman berlangsung. lamejs ~15–20× realtime,
sehingga worker tidak tertinggal; saat pengguna menekan Selesai hanya tersisa
`flush()` beberapa milidetik.

### Kontrak modul

`web/voice/mp3_recorder.js` mengekspos satu objek global:

```js
// Dart sudah meminta mikrofon lewat _openStream (izin, timeout, pesan error
// tetap di Dart). JS hanya menangani AudioContext/worklet/worker.
const rec = await Mp3VoiceRecorder.start(mediaStream);
rec.stop()   // -> Promise<{ buffer: ArrayBuffer, mime: 'audio/mpeg', durationMs }>
rec.cancel() // -> Promise<void>, membuang hasil
```

Alasan satu modul JS: seluruh interaksi AudioWorklet/Worker/encoder berada di
JavaScript; Dart hanya memanggil `start/stop/cancel` lewat `dart:js_interop`.
Ini menghindari tiga lapisan interop terpisah di Dart.

### Perubahan kode

- `lib/core/services/media_capture_web.dart`
  - `startVoiceRecording()` memakai `Mp3VoiceRecorder`; `stop()` mengembalikan
    `CapturedMedia` dengan `mime: 'audio/mpeg'` dan `durationMs` dari jumlah
    sample yang di-encode (bukan wall-clock).
  - Jalur video dan `takePhoto` tidak berubah.
  - Pesan error izin/tidak ada mikrofon tetap memakai helper yang ada.
- `web/voice/pcm-worklet.js` (baru): kirim `Float32Array` 128 frame per pesan.
- `web/voice/mp3_encoder_core.js` (baru): logika encode (Float32→Int16, blok
  1152 sample, hitung durasi) yang dipakai worker maupun self-check Node.
- `web/voice/mp3-worker.js` (baru): `importScripts` lame + core, jembatan pesan.
- `web/voice/mp3_recorder.js` (baru): objek global `Mp3VoiceRecorder` yang
  dipanggil Dart.
- `web/vendor/lame.min.js` + `web/vendor/lame.LICENSE` (baru, di-vendor).
- `lib/core/services/storage_web.dart`: mime `audio/mpeg` tidak perlu patch
  header; jalur patch WebM tetap ada untuk rekaman lama.

### Pemutar

Tidak ada perubahan kontrak `AudioStore`/`AudioService`. Rekaman baru memakai
`mime: 'audio/mpeg'`; `duration` dari metadata MP3 menjadi sumber utama.
`fallbackMs` (wall-clock tersimpan) tetap dipakai hanya bila metadata belum
terbaca.

## Penanganan error

| Kondisi | Perilaku |
| --- | --- |
| Izin mikrofon ditolak/timeout | Pesan yang sudah ada di `_openStream`/`_permissionHint` |
| `AudioWorklet` tidak didukung | `CaptureException` dengan saran perbarui browser (Safari 14.5+, Chrome 66+) |
| Worker gagal dibuat | `CaptureException`; tidak ada fallback main thread (buffer PCM puluhan MB rawan crash) |
| Rekaman nol sample | `stop()` mengembalikan `null`; dialog menampilkan pesan rekaman kosong |
| `AudioContext` suspended | `resume()` dipanggil saat start; jika masih suspended, resume pada aksi pengguna berikutnya |

## Pengujian

- Skrip cek mandiri Node: `web/voice/selfcheck.js` memuat `lame.min.js` dan
  `mp3_encoder_core.js`, meng-encode tone 1 detik, lalu walk tiap frame dan
  assert: MPEG-1 Layer III, bitrate 48 kbps, mode mono, serta durasi dari jumlah
  frame ≈ 1000 ms ± 100 ms. Jalankan: `node web/voice/selfcheck.js`. Ini menguji
  jalur encode yang sama dengan worker tanpa framework.
- `flutter analyze` dan `flutter test` harus tetap hijau (144 tes saat ini).

## Risiko

- `lamejs` tidak lagi aktif dirawat; pin versi dan vendor file agar tidak
  berubah diam-diam.
- Safari lama (<14.5) tidak punya AudioWorklet; browser tersebut memang sudah
  tidak mendukung perekaman aplikasi ini.
- Kualitas 48 kbps mono cukup untuk suara; musik latar akan terdengar tipis.
  Jika dibutuhkan, naikkan ke 64 kbps (0,48 MB/menit) tanpa perubahan kode lain.

## Alternatif yang ditolak

- **WAV PCM**: seek paling sederhana, tetapi 1,9 MB/menit; tidak cocok untuk
  rekaman >10 menit.
- **Decode WebM → WAV saat stop**: decode float32 butuh RAM besar
  (10 menit ≈ 115 MB) dan rawan crash di HP.
- **Perbaiki header WebM**: tetap tanpa `Cues`, seek berisiko rewel; byte surgery
  rumit dan sulit diuji.
- **WebCodecs AudioEncoder + Opus**: paling kecil, tetapi Safari baru mendukung
  di versi 26; butuh muxer Ogg sendiri dan fallback kedua.
- **Pemilih file perekam bawaan**: file pasti seekable, tetapi UX keluar app dan
  tidak bisa membuka perekam sistem dari browser secara andal.
