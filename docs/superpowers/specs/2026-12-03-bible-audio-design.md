# Alkitab Audio — Desain

Tanggal: 2026-12-03

## Tujuan

Memutar audio pembacaan Alkitab per pasal, menyorot ayat yang sedang dibacakan
(gaya karaoke), mendukung cache offline setelah unduhan pertama, dan menyimpan
pemetaan terjemahan → sumber audio di database klien.

Cakupan awal: hanya audio TB Alkitab Suara (`tbsuara`). Skema dibuat generik agar
versi lain bisa ditambah tanpa mengubah kode klien.

## Fakta terverifikasi

- Timing per ayat tersedia inline di
  `https://karaoke.sabda.org/chapter.php?book=Kej&chapter=1&version=tbsuara`
  sebagai `<span data-begin="30.52" data-dur="6.54"><sup>1</sup>…</span>`.
  Granularitas = satu ayat.
- Halaman karaoke tidak mengirim header CORS → browser PWA tidak bisa fetch
  langsung. Perlu proxy di `alkitab-api`.
- `https://media.sabda.org/alkitab_audio/.../mp3/mobile/…mp3` mengirim
  `Access-Control-Allow-Origin: *` → mp3 bisa diunduh langsung oleh browser.
- Durasi audio `cd` dan `mobile` untuk Kejadian 1: 497,11 s vs 497,23 s
  (selisih 0,12 s). Timing karaoke valid dipakai untuk mp3 `mobile/`.
- Kode kitab karaoke lengkap 66 entri tersedia di halaman karaoke
  (`Kej`, `Kel`, …), selaras urutan kanonik 1–66.
- Sebagian versi karaoke tidak punya `data-begin` (`tb`, `bis`); versi
  `tbsuara`, `ayt_ai`, `kjv` punya.

## Arsitektur

```
PWA (Flutter web)
  AudioSheet / ReaderScreen
        │
        ▼
  AudioStore ──positionStream──► verseAt() ──► activeVerse
        │                                        │
        ▼                                        ▼
  AudioChapterService                     VerseList (sorot + auto-scroll)
        │  GET /api/audio/timings
        │  GET mp3 (media.sabda.org)
        ▼
  StorageService (IndexedDB)  ── cache mp3 + timing JSON

alkitab-api (Flask)
  GET /api/audio/timings ── fetch karaoke.sabda.org (sekali)
                         └─ parse timing → cache JSON di disk
```

## Backend (`alkitab-api`)

### Endpoint `GET /api/audio/timings`

Query:

| Param     | Validasi                         |
|-----------|----------------------------------|
| `version` | `^[a-z0-9_]{1,32}$`              |
| `book`    | integer 1–66 (urutan kanonik)    |
| `chapter` | integer ≥ 1                      |

Alur:

1. Kembalikan cache `data/cache/audio_timings/<version>_<bookId>_<chapter>.json`
   bila ada.
2. Petakan `bookId` → kode karaoke (konstanta 66 entri di `app.py`).
3. Fetch `https://karaoke.sabda.org/chapter.php?book=<kode>&chapter=<n>&version=<version>`
   memakai `urllib.request` (stdlib) dengan User-Agent browser.
4. Parse `<source src="…">`; ubah `/mp3/cd/` → `/mp3/mobile/` menjadi `audio_url`.
5. Parse semua `<span data-begin data-dur>`; nomor ayat dari `<sup>N</sup>`;
   `end = begin + dur`.
6. Simpan cache, kembalikan JSON.

Response 200:

```json
{
  "version": "tbsuara",
  "book": 1,
  "chapter": 1,
  "audio_url": "https://media.sabda.org/alkitab_audio/tb_alkitabsuara/pl/mp3/mobile/01_kejadian/01_kej01.mp3",
  "verses": [
    {"verse": 1, "begin": 30.52, "end": 37.06}
  ]
}
```

- Tidak ada ayat terparsing atau upstream gagal → 502 dengan pesan jelas.
- Parameter tidak valid → 400.

### Manifest

Tambahkan blok `audio` ke entri manifest (mis. `data/output/manifest.json`):

```json
"audio": {
  "id": "tbsuara",
  "name": "TB Alkitab Suara",
  "base_url": "https://media.sabda.org/alkitab_audio/tb_alkitabsuara",
  "karaoke_version": "tbsuara",
  "has_timings": true
}
```

Entri katalog tanpa audio boleh tidak punya blok ini.

## Database klien (`user_data.db`, schema v6)

Tabel baru:

```dart
class AudioSources extends Table {
  TextColumn get translationId => text()();  // cocok dengan translation.id
  TextColumn get audioId => text()();
  TextColumn get name => text()();
  TextColumn get baseUrl => text()();
  TextColumn get karaokeVersion => text()();
  BoolColumn get hasTimings => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {translationId};
}
```

- Migration `from < 6` → `createTable(audioSources)`.
- Metode: `saveAudioSource(AudioSourceCompanion)` dan
  `audioSourceFor(String translationId)`.
- Diisi saat `DownloadStore.loadManifest()` / `downloadTranslation()` dari blok
  `audio` manifest. `DownloadStore` menerima `UserDb`.

## Layanan klien

`lib/core/services/audio_chapter_service.dart`

```dart
class VerseTiming { final int verse; final double begin; final double end; }
class AudioChapter { final String audioUrl; final List<VerseTiming> verses; }
```

- `fetchChapter({audioId, karaokeVersion, bookId, chapter})` → `ApiClient.audioTimings(version: karaokeVersion, ...)`.
  `audioId` hanya untuk kunci cache; `karaokeVersion` dikirim sebagai query `version`.
- `downloadChapter(...)`: unduh mp3 + timing JSON, simpan ke storage:
  - mp3: `audio_<audioId>_<bookId>_<chapter>`
  - timing: `timing_<audioId>_<bookId>_<chapter>`
  - progress callback untuk UI.
- `loadCached(...)`: baca timing dari storage (offline).
- `isCached(...)`: cek keberadaan kedua key.

`ApiClient` tambah `Future<AudioChapter> audioTimings({version, bookId, chapter})`
ke `GET /api/audio/timings`.

Fungsi murni teruji:

```dart
int? verseAt(Duration position, List<VerseTiming> timings)
```

- `position < timings.first.begin` → ayat pertama.
- `begin <= position < end` → ayat itu.
- `position >= timings.last.end` → `null` (audio selesai) atau ayat terakhir
  bila masih ada ekor; tetapkan `null` saat selesai agar sorotan hilang.

## AudioStore

Field baru:

- `@observable int activeVerse`
- `@observable bool followAudio = true`
- `@observable bool downloading`
- `@observable double downloadProgress`
- `@observable int activeBookId`, `activeChapter`
- `List<VerseTiming> chapterTimings`

Perilaku:

- `positionStream` → `verseAt(position)` → `activeVerse`.
- `prepareChapter(...)`: bila belum cache, unduh timing + mp3 (butuh online);
  gagal jelas bila offline dan belum ada cache.
- `playChapter(...)`: `prepareChapter` lalu muat timing, putar mp3, set
  `activeBookId/activeChapter`.
- `stopFollowing()` → `followAudio = false`.
- `resumeFollowing()` → `followAudio = true`.
- `seekTo` tetap menghitung `activeVerse` dari posisi baru.

`AudioStore` menerima `AudioChapterService` (yang membungkus storage, API, DB).

## UI

- `VerseRow`: prop `active`; latar `primarySoft` (gelap: accent) + garis kiri
  `primary`; menang atas `highlighted`/`selected`.
- `VerseList`: prop `activeVerse`, `followAudio`, `onFollowAudio(bool)`.
  Saat `activeVerse` berubah dan `followAudio` → `Scrollable.ensureVisible`
  (alignment 0.35, 250 ms) memakai `GlobalKey` yang sudah ada. Gulir manual
  (`ScrollStartNotification` dengan `dragDetails != null`) → `onFollowAudio(false)`.
- `ReaderScreen`: teruskan `audio.activeVerse` ke `VerseList` hanya bila
  `audio.activeBookId == bible.bookId && audio.activeChapter == bible.chapter`.
- `AudioSheet`: tombol "Unduh audio pasal" memanggil `prepareChapter` dengan
  progress; indikator ayat aktif; toggle "Ikuti audio".

## Penanganan error

- Offline & chapter belum di-cache → pesan "Audio belum diunduh. Sambungkan
  internet untuk mengunduh pasal ini."
- Endpoint timing gagal → pesan "Timing audio tidak tersedia."; pemutaran
  audio tetap boleh jalan tanpa sorotan.
- Versi tanpa blok audio / `hasTimings = false` → tombol audio & sorotan
  disembunyikan; pemutaran tidak ditawarkan.

## Tes

Backend:

- `alkitab-api/tests/test_audio_timings.py`: parsing fixture HTML (begin/dur,
  urutan ayat, URL `mobile`), validasi parameter, cache, upstream gagal.

Klien:

- Unit `verseAt`: sebelum ayat pertama, di dalam interval, batas `end`,
  setelah akhir.
- `AudioStore`: aktif ayat mengikuti posisi; `followAudio` berhenti saat
  diminta.
- Widget: `VerseList` menyorot ayat aktif tanpa auto-scroll saat
  `followAudio = false`.

Verifikasi: seluruh `flutter test`, `flutter build web --release`, dan tes
backend lulus.

## Bukan cakupan

- Unduh per kitab atau seluruh Alkitab.
- Versi audio selain TB.
- Layar kelola/hapus cache audio.
- Sorotan per kata (hanya per ayat).
