# Alkitab Audio Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Putar audio pembacaan Alkitab per pasal, sorot ayat yang sedang dibacakan dengan auto-scroll, cache mp3+timing di perangkat untuk offline, dan simpan mapping terjemahan→audio di `user_data.db`.

**Architecture:** Backend Flask baru menyajikan `/api/audio/timings` (mem-parse halaman karaoke SABDA sekali, cache JSON di disk). Klien mengunduh timing + mp3 `mobile/` ke IndexedDB lewat `AudioChapterService`; `AudioStore` memetakan `positionStream` ke nomor ayat aktif; `VerseList` menyorot dan menggulir ayat aktif.

**Tech Stack:** Flask 3 (stdlib `urllib`, `unittest`), Flutter web, MobX, drift, `just_audio`, Dio, IndexedDB (`idb_shim`).

**Catatan repo:** `/Users/vendywira/Code/alkitab` BUKAN repo git. Langkah `git commit` di template diganti dengan checkpoint verifikasi; jangan jalankan `git`.

---

## File Structure

Backend (`/Users/vendywira/Code/alkitab/alkitab-api`):

| File | Tanggung jawab |
|------|----------------|
| `app.py` | Endpoint `/api/audio/timings`, peta kode kitab, parser, cache disk |
| `data/output/manifest.json` | Blok `audio` untuk TB |
| `tests/test_audio_timings.py` | Tes parser + endpoint + validasi |

Klien (`/Users/vendywira/Code/alkitab/alkitab-pwa`):

| File | Tanggung jawab |
|------|----------------|
| `lib/core/services/audio_chapter.dart` | Model `VerseTiming`, `AudioChapter`, fungsi murni `verseAt` |
| `lib/core/services/audio_chapter_service.dart` | Fetch timing, unduh mp3+timing, cache, kunci storage |
| `lib/core/network/api_client.dart` | `audioTimings()` + `ManifestAudio` pada `Manifest` |
| `lib/core/db/user_db.dart` | Tabel `AudioSources`, schema v6, query |
| `lib/features/download_manager/download_store.dart` | Simpan mapping audio dari manifest |
| `lib/features/audio_player/audio_store.dart` | Ayat aktif, unduh pasal, putar, follow |
| `lib/features/audio_player/audio_sheet.dart` | Tombol unduh, indikator ayat, toggle ikuti |
| `lib/shared/widgets/verse_row.dart` | Gaya ayat aktif |
| `lib/features/reader/verse_list.dart` | Auto-scroll + hentikan saat gulir manual |
| `lib/features/reader/reader_screen.dart` | Hubungkan state audio ke daftar ayat |
| `lib/core/bootstrap.dart` | Rakit `AudioChapterService` + `AudioStore` |
| `test/harness.dart`, `test/fake_server.dart` | Dukungan tes |

---

## Task 1: Backend parser + endpoint

**Files:**
- Modify: `/Users/vendywira/Code/alkitab/alkitab-api/app.py`
- Create: `/Users/vendywira/Code/alkitab/alkitab-api/tests/test_audio_timings.py`

- [ ] **Step 1: Tulis tes yang gagal**

Buat `tests/test_audio_timings.py`:

```python
import json
import os
import tempfile
import unittest
from unittest import mock

import app as server

HTML = """
<audio id="passage-audio">
  <source src="https://media.sabda.org/alkitab_audio/tb_alkitabsuara/pl/mp3/cd/01_kejadian/01_kej01.mp3" type="audio/mp3"></source>
</audio>
<div id="passage-text">
  <div class="p"><span data-dur="6.54" data-begin="30.52"><sup>1</sup> Ayat satu.</span></div>
  <div class="p"><span data-dur="13.54" data-begin="37.06"><sup>2</sup> Ayat dua.</span></div>
</div>
"""


class ParseTest(unittest.TestCase):
    def test_parse_begin_dur_and_mobile_url(self):
        src, verses = server.parse_audio_page(HTML)
        self.assertEqual(
            src,
            "https://media.sabda.org/alkitab_audio/tb_alkitabsuara/pl/mp3/mobile/01_kejadian/01_kej01.mp3",
        )
        self.assertEqual(len(verses), 2)
        self.assertEqual(verses[0], {"verse": 1, "begin": 30.52, "end": 37.06})
        self.assertEqual(verses[1]["verse"], 2)

    def test_parse_without_timing_returns_empty(self):
        _, verses = server.parse_audio_page("<div>no timing</div>")
        self.assertEqual(verses, [])


class EndpointTest(unittest.TestCase):
    def setUp(self):
        self.cache = tempfile.TemporaryDirectory()
        self.addCleanup(self.cache.cleanup)
        patcher = mock.patch.object(server, "CACHE_DIR", self.cache.name)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.client = server.app.test_client()

    def test_version_validation(self):
        self.assertEqual(
            self.client.get("/api/audio/timings?version=TBS&book=1&chapter=1").status_code,
            400,
        )

    def test_book_validation(self):
        self.assertEqual(
            self.client.get("/api/audio/timings?version=tbsuara&book=99&chapter=1").status_code,
            400,
        )

    def test_fetch_and_cache(self):
        with mock.patch.object(server, "fetch_audio_page", return_value=HTML) as fetch:
            first = self.client.get("/api/audio/timings?version=tbsuara&book=1&chapter=1")
            self.assertEqual(first.status_code, 200)
            payload = first.get_json()
            self.assertEqual(payload["book"], 1)
            self.assertTrue(payload["audio_url"].endswith("01_kej01.mp3"))
            self.assertEqual(len(payload["verses"]), 2)
            fetch.assert_called_once()

            second = self.client.get("/api/audio/timings?version=tbsuara&book=1&chapter=1")
            self.assertEqual(second.status_code, 200)
            fetch.assert_called_once()  # dari cache

    def test_upstream_failure_is_502(self):
        with mock.patch.object(server, "fetch_audio_page", side_effect=OSError("down")):
            res = self.client.get("/api/audio/timings?version=tbsuara&book=1&chapter=1")
            self.assertEqual(res.status_code, 502)


if __name__ == "__main__":
    unittest.main()
```

- [ ] **Step 2: Jalankan tes, pastikan gagal**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-api && python3 -m unittest tests.test_audio_timings -v
```
Expected: FAIL `AttributeError: module 'app' has no attribute 'parse_audio_page'`.

- [ ] **Step 3: Implementasi di `app.py`**

Tambahkan import di atas:

```python
import re
import urllib.request
```

Tambahkan setelah `TRANSLATIONS_PATH`:

```python
CACHE_DIR = os.path.join(BASE_DIR, "data", "cache", "audio_timings")
KARAOKE_URL = "https://karaoke.sabda.org/chapter.php"

# Urutan kanonik 1-66 -> kode book karaoke SABDA.
BOOK_CODES = [
    "Kej", "Kel", "Ima", "Bil", "Ula", "Yos", "Hak", "Rut", "1Sa", "2Sa",
    "1Ra", "2Ra", "1Ta", "2Ta", "Ezr", "Neh", "Est", "Ayb", "Mzm", "Ams",
    "Pkh", "Kid", "Yes", "Yer", "Rat", "Yeh", "Dan", "Hos", "Yoe", "Amo",
    "Oba", "Yun", "Mik", "Nah", "Hab", "Zef", "Hag", "Zak", "Mal", "Mat",
    "Mrk", "Luk", "Yoh", "Kis", "Rom", "1Ko", "2Ko", "Gal", "Efe", "Flp",
    "Kol", "1Te", "2Te", "1Ti", "2Ti", "Tit", "Flm", "Ibr", "Yak", "1Pt",
    "2Pt", "1Yo", "2Yo", "3Yo", "Yud", "Why",
]

_SPAN_RE = re.compile(r"<span\b([^>]*)>(.*?)</span>", re.S)
_BEGIN_RE = re.compile(r'data-begin="([0-9.]+)"')
_DUR_RE = re.compile(r'data-dur="([0-9.]+)"')
_SUP_RE = re.compile(r"<sup[^>]*>(\d+)</sup>")
_SOURCE_RE = re.compile(r'<source[^>]*src="([^"]+)"')


def parse_audio_page(html):
    """Ambil URL audio mobile dan timing per ayat dari halaman karaoke."""
    match = _SOURCE_RE.search(html)
    source = match.group(1) if match else ""
    if source:
        source = source.replace("/mp3/cd/", "/mp3/mobile/")
    verses = []
    for attrs, body in _SPAN_RE.findall(html):
        begin = _BEGIN_RE.search(attrs)
        dur = _DUR_RE.search(attrs)
        verse = _SUP_RE.search(body)
        if not (begin and dur and verse):
            continue
        start = float(begin.group(1))
        verses.append(
            {
                "verse": int(verse.group(1)),
                "begin": start,
                "end": round(start + float(dur.group(1)), 2),
            }
        )
    return source, verses


def fetch_audio_page(url):
    req = urllib.request.Request(
        url, headers={"User-Agent": "Mozilla/5.0 (compatible; alkitab-audio)"}
    )
    with urllib.request.urlopen(req, timeout=20) as resp:
        return resp.read().decode("utf-8", "replace")
```

Tambahkan route sebelum `@app.route("/api/download/<filename>"...)`:

```python
@app.route("/api/audio/timings", methods=["GET"])
def audio_timings():
    version = str(request.args.get("version", "")).strip().lower()
    if not re.fullmatch(r"[a-z0-9_]{1,32}", version):
        abort(400, description="Versi audio tidak valid.")
    try:
        book = int(request.args.get("book", ""))
        chapter = int(request.args.get("chapter", ""))
    except (TypeError, ValueError):
        abort(400, description="Nomor kitab/pasal tidak valid.")
    if not 1 <= book <= 66 or chapter < 1:
        abort(400, description="Nomor kitab/pasal di luar jangkauan.")

    cache_path = os.path.join(CACHE_DIR, f"{version}_{book}_{chapter}.json")
    if os.path.isfile(cache_path):
        return jsonify(_read_json(cache_path))

    url = (
        f"{KARAOKE_URL}?book={BOOK_CODES[book - 1]}"
        f"&chapter={chapter}&version={version}"
    )
    try:
        html = fetch_audio_page(url)
    except Exception:
        abort(502, description="Halaman audio tidak bisa diambil.")

    audio_url, verses = parse_audio_page(html)
    if not verses:
        abort(502, description="Timing audio tidak ditemukan.")

    payload = {
        "version": version,
        "book": book,
        "chapter": chapter,
        "audio_url": audio_url,
        "verses": verses,
    }
    os.makedirs(CACHE_DIR, exist_ok=True)
    with open(cache_path, "w", encoding="utf-8") as f:
        json.dump(payload, f)
    return jsonify(payload)
```

- [ ] **Step 4: Jalankan tes, pastikan lulus**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-api && python3 -m unittest tests.test_audio_timings -v
```
Expected: `OK` (6 tes).

- [ ] **Step 5: Tes manual endpoint live**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-api && python3 -c "import app; c=app.app.test_client(); r=c.get('/api/audio/timings?version=tbsuara&book=1&chapter=1'); print(r.status_code); print(r.get_json()['verses'][:2])"
```
Expected: `200` lalu list dua timing pertama.

---

## Task 2: Manifest audio block + dokumentasi

**Files:**
- Modify: `/Users/vendywira/Code/alkitab/alkitab-api/data/output/manifest.json`
- Modify: `/Users/vendywira/Code/alkitab/alkitab-pwa/docs/backend.md`

- [ ] **Step 1: Tambah blok audio ke manifest**

Sisipkan sebelum `"audio_packages": []`:

```json
  "audio": {
    "id": "tbsuara",
    "name": "TB Alkitab Suara",
    "base_url": "https://media.sabda.org/alkitab_audio/tb_alkitabsuara",
    "karaoke_version": "tbsuara",
    "has_timings": true
  },
```

- [ ] **Step 2: Verifikasi JSON valid**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-api && python3 -c "import json; print(json.load(open('data/output/manifest.json'))['audio']['id'])"
```
Expected: `tbsuara`

- [ ] **Step 3: Dokumentasikan endpoint**

Tambahkan ke `alkitab-pwa/docs/backend.md` setelah bagian `GET /api/download/<filename>`:

```markdown
### `GET /api/audio/timings`

Query: `version` (mis. `tbsuara`), `book` (1–66 urutan kanonik), `chapter`.

Response 200:

    {
      "version": "tbsuara",
      "book": 1,
      "chapter": 1,
      "audio_url": "https://media.sabda.org/.../mp3/mobile/01_kejadian/01_kej01.mp3",
      "verses": [{"verse": 1, "begin": 30.52, "end": 37.06}]
    }

Server mem-parse halaman karaoke SABDA sekali lalu menyimpan cache JSON di
`data/cache/audio_timings/`. Parameter tidak valid → 400; upstream gagal →
502. Manifest punya blok `audio` (`id`, `name`, `base_url`,
`karaoke_version`, `has_timings`) untuk memetakan terjemahan ke sumber audio.
```

---

## Task 3: Model timing + fungsi `verseAt`

**Files:**
- Create: `/Users/vendywira/Code/alkitab/alkitab-pwa/lib/core/services/audio_chapter.dart`
- Create: `/Users/vendywira/Code/alkitab/alkitab-pwa/test/audio_chapter_test.dart`

- [ ] **Step 1: Tulis tes yang gagal**

Buat `test/audio_chapter_test.dart`:

```dart
import 'package:alkitab_pwa/core/services/audio_chapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const timings = [
    VerseTiming(verse: 1, begin: 10, end: 20),
    VerseTiming(verse: 2, begin: 20, end: 35),
    VerseTiming(verse: 3, begin: 35, end: 40),
  ];

  test('sebelum ayat pertama memakai ayat pertama', () {
    expect(verseAt(const Duration(seconds: 5), timings), 1);
  });

  test('di dalam interval mengembalikan ayat itu', () {
    expect(verseAt(const Duration(seconds: 25), timings), 2);
  });

  test('batas end berpindah ke ayat berikutnya', () {
    expect(verseAt(const Duration(seconds: 20), timings), 2);
  });

  test('setelah akhir mengembalikan null', () {
    expect(verseAt(const Duration(seconds: 40), timings), isNull);
  });

  test('daftar kosong mengembalikan null', () {
    expect(verseAt(const Duration(seconds: 1), const []), isNull);
  });

  test('json bolak-balik utuh', () {
    final chapter = AudioChapter(
      audioUrl: 'https://x/a.mp3',
      verses: timings,
    );
    final round = AudioChapter.fromJson(chapter.toJson());
    expect(round.audioUrl, chapter.audioUrl);
    expect(round.verses.length, 3);
    expect(round.verses[1].begin, 20);
  });
}
```

- [ ] **Step 2: Jalankan tes, pastikan gagal**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/audio_chapter_test.dart
```
Expected: FAIL `Target of URI doesn't exist`.

- [ ] **Step 3: Implementasi model**

Buat `lib/core/services/audio_chapter.dart`:

```dart
/// Satu ayat dalam timeline audio pasal.
class VerseTiming {
  const VerseTiming({
    required this.verse,
    required this.begin,
    required this.end,
  });

  final int verse;
  final double begin;
  final double end;

  factory VerseTiming.fromJson(Map<String, dynamic> json) => VerseTiming(
    verse: (json['verse'] as num).toInt(),
    begin: (json['begin'] as num).toDouble(),
    end: (json['end'] as num).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'verse': verse,
    'begin': begin,
    'end': end,
  };
}

/// Timing + URL audio untuk satu pasal.
class AudioChapter {
  const AudioChapter({required this.audioUrl, required this.verses});

  final String audioUrl;
  final List<VerseTiming> verses;

  factory AudioChapter.fromJson(Map<String, dynamic> json) => AudioChapter(
    audioUrl: '${json['audio_url'] ?? ''}',
    verses: [
      for (final item in (json['verses'] as List? ?? const []))
        if (item is Map<String, dynamic>) VerseTiming.fromJson(item),
    ],
  );

  Map<String, dynamic> toJson() => {
    'audio_url': audioUrl,
    'verses': [for (final v in verses) v.toJson()],
  };
}

/// Nomor ayat pada [position]; null bila audio sudah lewat ayat terakhir.
int? verseAt(Duration position, List<VerseTiming> timings) {
  if (timings.isEmpty) return null;
  final seconds = position.inMilliseconds / 1000.0;
  if (seconds < timings.first.begin) return timings.first.verse;
  for (final t in timings) {
    if (seconds >= t.begin && seconds < t.end) return t.verse;
  }
  return null;
}
```

- [ ] **Step 4: Jalankan tes, pastikan lulus**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/audio_chapter_test.dart
```
Expected: `All tests passed!`

---

## Task 4: ApiClient `audioTimings` + `ManifestAudio`

**Files:**
- Modify: `lib/core/network/api_client.dart`
- Modify: `test/fake_server.dart`

- [ ] **Step 1: Tambah dukungan fake server**

Di `test/fake_server.dart`, tambahkan field di kelas `FakeServer`:

```dart
  Map<String, dynamic> audioTimings = {
    'version': 'tbsuara',
    'book': 1,
    'chapter': 1,
    'audio_url': 'https://media.sabda.org/alkitab_audio/tb_alkitabsuara/pl/mp3/mobile/01_kejadian/01_kej01.mp3',
    'verses': [
      {'verse': 1, 'begin': 10.0, 'end': 20.0},
      {'verse': 2, 'begin': 20.0, 'end': 35.0},
    ],
  };
```

Di `entry()`, sisipkan sebelum `'audio_packages': <Object>[]`:

```dart
    'audio': {
      'id': 'tbsuara',
      'name': 'TB Alkitab Suara',
      'base_url': 'https://media.sabda.org/alkitab_audio/tb_alkitabsuara',
      'karaoke_version': 'tbsuara',
      'has_timings': true,
    },
```

Di `fetch()`, tambahkan sebelum baris `return ResponseBody.fromBytes(zip, 200);`:

```dart
    if (options.path.endsWith('/api/audio/timings')) {
      return json(audioTimings);
    }
```

- [ ] **Step 2: Implementasi `ManifestAudio` dan `audioTimings`**

Di `lib/core/network/api_client.dart`, tambahkan import:

```dart
import '../services/audio_chapter.dart';
```

Tambahkan kelas sebelum `class Manifest`:

```dart
class ManifestAudio {
  const ManifestAudio({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.karaokeVersion,
    this.hasTimings = true,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String karaokeVersion;
  final bool hasTimings;

  factory ManifestAudio.fromJson(Map<String, dynamic> json) => ManifestAudio(
    id: '${json['id'] ?? ''}',
    name: '${json['name'] ?? ''}',
    baseUrl: '${json['base_url'] ?? ''}',
    karaokeVersion: '${json['karaoke_version'] ?? ''}',
    hasTimings: json['has_timings'] != false,
  );
}
```

Di `Manifest`, tambahkan field dan parameter:

```dart
  final ManifestAudio? audio;
```

Pada constructor tambahkan `this.audio,` setelah `required this.dbSchemaVersion,`.
Pada `Manifest.fromJson` tambahkan:

```dart
    audio: json['audio'] is Map<String, dynamic>
        ? ManifestAudio.fromJson(json['audio'] as Map<String, dynamic>)
        : null,
```

Tambahkan method di `ApiClient` setelah `translations()`:

```dart
  Future<AudioChapter> audioTimings({
    required String version,
    required int bookId,
    required int chapter,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/audio/timings',
      queryParameters: {
        'version': version,
        'book': bookId,
        'chapter': chapter,
      },
    );
    return AudioChapter.fromJson(res.data ?? <String, dynamic>{});
  }
```

- [ ] **Step 3: Verifikasi kompilasi + tes yang ada**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/translation_catalog_test.dart test/audio_chapter_test.dart
```
Expected: semua lulus.

---

## Task 5: Tabel `AudioSources` + simpan dari manifest

**Files:**
- Modify: `lib/core/db/user_db.dart`
- Modify: `lib/features/download_manager/download_store.dart`
- Regenerate: `lib/core/db/user_db.g.dart`
- Modify: `lib/core/bootstrap.dart`, `test/harness.dart`

- [ ] **Step 1: Tambah tabel + migrasi**

Di `lib/core/db/user_db.dart`, tambahkan sebelum `@DataClassName('SettingRow')`:

```dart
@DataClassName('AudioSourceRow')
class AudioSources extends Table {
  TextColumn get translationId => text()();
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

Tambahkan `AudioSources,` ke daftar `tables:` di `@DriftDatabase`.
Ubah `schemaVersion` menjadi `6`, dan tambahkan di `onUpgrade`:

```dart
      if (from < 6) {
        await m.createTable(audioSources);
      }
```

Tambahkan method di `UserDb` sebelum `Future<String?> setting`:

```dart
  Future<void> saveAudioSource(AudioSourcesCompanion row) =>
      into(audioSources).insertOnConflictUpdate(row);

  Future<AudioSourceRow?> audioSourceFor(String translationId) =>
      (select(audioSources)
            ..where((a) => a.translationId.equals(translationId)))
          .getSingleOrNull();
```

- [ ] **Step 2: Regenerate kode drift**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && dart run build_runner build --delete-conflicting-outputs
```
Expected: `Succeeded` dan `user_db.g.dart` memuat `audioSources`.

- [ ] **Step 3: Simpan mapping dari manifest di `DownloadStore`**

Di `download_store.dart`, tambahkan import:

```dart
import '../../core/db/user_db.dart';
```

Ubah constructor dan field:

```dart
  _DownloadStore(this.api, this.service, {required this.prefs, this.user});

  final UserDb? user;
```

Di `loadManifest()`, setelah `manifest = await api.manifest(...)` tambahkan:

```dart
      await _saveAudio(manifest!);
```

Di `downloadTranslation()`, setelah `done = true;` tambahkan:

```dart
      await _saveAudio(m);
```

Tambahkan method sebelum `Future<bool> _usable(`:

```dart
  Future<void> _saveAudio(Manifest m) async {
    final audio = m.audio;
    final db = user;
    if (audio == null || db == null) return;
    await db.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: m.translationId,
        audioId: audio.id,
        name: audio.name,
        baseUrl: audio.baseUrl,
        karaokeVersion: audio.karaokeVersion,
        hasTimings: Value(audio.hasTimings),
      ),
    );
  }
```

Tambahkan import `package:drift/drift.dart' show Value;` bila belum ada.

- [ ] **Step 4: Rakit di bootstrap + harness**

Di `lib/core/bootstrap.dart`, ubah:

```dart
    downloads: DownloadStore(
      client,
      downloader,
      prefs: prefs,
      user: manager.user,
    ),
```

Di `test/harness.dart`, ubah:

```dart
    downloads: DownloadStore(
      api,
      downloadService,
      prefs: prefs,
      user: user,
    ),
```

- [ ] **Step 5: Tes mapping tersimpan**

Tambahkan tes ke `test/translation_catalog_test.dart` (di dalam `main()`):

```dart
  test('manifest audio disimpan ke user DB', () async {
    final good = await fullContentBytes();
    final zip = buildZip(good);
    final server = FakeServer(zip: zip, checksum: checksumOf(zip));
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    SharedPreferences.setMockInitialValues({'content_version': 2});
    final prefs = await SharedPreferences.getInstance();
    final api = client(server);
    final store = DownloadStore(
      api,
      DownloadService(api, MemoryStorage()),
      prefs: prefs,
      user: user,
    );

    await store.loadManifest();

    final source = await user.audioSourceFor('tb');
    expect(source, isNotNull);
    expect(source!.audioId, 'tbsuara');
    expect(source.karaokeVersion, 'tbsuara');
  });
```

Tambahkan import di atas file:

```dart
import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart' show NativeDatabase;
```

- [ ] **Step 6: Jalankan tes**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/translation_catalog_test.dart test/bootstrap_test.dart
```
Expected: semua lulus.

---

## Task 6: `AudioChapterService` (unduh + cache)

**Files:**
- Create: `lib/core/services/audio_chapter_service.dart`
- Create: `test/audio_chapter_service_test.dart`

- [ ] **Step 1: Tulis tes yang gagal**

Buat `test/audio_chapter_service_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/audio_chapter_service.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';

import 'fake_server.dart';
import 'harness.dart' show MemoryStorage;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('unduh menyimpan mp3 + timing, lalu bisa dibaca offline', () async {
    final server = FakeServer(
      zip: buildZip(const [1]),
      checksum: checksumOf(buildZip(const [1])),
    );
    final api = ApiClient(dio: Dio()..httpClientAdapter = server);
    final storage = MemoryStorage();
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB Alkitab Suara',
        baseUrl: 'https://media.sabda.org/alkitab_audio/tb_alkitabsuara',
        karaokeVersion: 'tbsuara',
      ),
    );
    final service = AudioChapterService(api, storage, user);

    final chapter = await service.downloadChapter(
      audioId: 'tbsuara',
      karaokeVersion: 'tbsuara',
      bookId: 1,
      chapter: 1,
    );

    expect(chapter.verses.first.verse, 1);
    expect(
      storage.files.containsKey('audio_tbsuara_1_1'),
      isTrue,
    );
    final timing = jsonDecode(
      utf8.decode(storage.files['timing_tbsuara_1_1']!),
    );
    expect(timing['verses'], isA<List>());

    expect(
      await service.isCached(audioId: 'tbsuara', bookId: 1, chapter: 1),
      isTrue,
    );
    final cached = await service.loadCached(
      audioId: 'tbsuara',
      bookId: 1,
      chapter: 1,
    );
    expect(cached!.verses.length, 2);
  });

  test('sumber audio dicari lewat translation id', () async {
    final user = UserDb(DatabaseConnection(NativeDatabase.memory()));
    addTearDown(user.close);
    await user.saveAudioSource(
      AudioSourcesCompanion.insert(
        translationId: 'tb',
        audioId: 'tbsuara',
        name: 'TB',
        baseUrl: 'u',
        karaokeVersion: 'tbsuara',
      ),
    );
    final service = AudioChapterService(
      ApiClient(dio: Dio()),
      MemoryStorage(),
      user,
    );
    final source = await service.sourceFor('tb');
    expect(source!.audioId, 'tbsuara');
    expect(await service.sourceFor('bis'), isNull);
  });
}
```

- [ ] **Step 2: Jalankan tes, pastikan gagal**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/audio_chapter_service_test.dart
```
Expected: FAIL `Target of URI doesn't exist`.

- [ ] **Step 3: Implementasi**

Buat `lib/core/services/audio_chapter_service.dart`:

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../db/user_db.dart';
import '../network/api_client.dart';
import 'audio_chapter.dart';
import 'storage_service.dart';

/// Sumber audio aktif untuk satu terjemahan.
class AudioChapterService {
  AudioChapterService(this.api, this.storage, this.user);

  final ApiClient api;
  final StorageService storage;
  final UserDb user;

  Future<AudioSourceRow?> sourceFor(String translationId) =>
      user.audioSourceFor(translationId);

  static String audioKey(String audioId, int bookId, int chapter) =>
      'audio_${audioId}_${bookId}_$chapter';

  static String timingKey(String audioId, int bookId, int chapter) =>
      'timing_${audioId}_${bookId}_$chapter';

  Future<bool> isCached({
    required String audioId,
    required int bookId,
    required int chapter,
  }) async {
    final audio = await storage.readFile(audioKey(audioId, bookId, chapter));
    final timing = await storage.readFile(timingKey(audioId, bookId, chapter));
    return audio != null && timing != null;
  }

  Future<AudioChapter?> loadCached({
    required String audioId,
    required int bookId,
    required int chapter,
  }) async {
    final bytes = await storage.readFile(timingKey(audioId, bookId, chapter));
    if (bytes == null) return null;
    final json = jsonDecode(utf8.decode(bytes));
    if (json is! Map<String, dynamic>) return null;
    return AudioChapter.fromJson(json);
  }

  Future<AudioChapter> downloadChapter({
    required String audioId,
    required String karaokeVersion,
    required int bookId,
    required int chapter,
    void Function(double progress)? onProgress,
  }) async {
    final data = await api.audioTimings(
      version: karaokeVersion,
      bookId: bookId,
      chapter: chapter,
    );
    final res = await api.dio.get<List<int>>(
      data.audioUrl,
      options: Options(responseType: ResponseType.bytes),
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
    );
    final mp3 = Uint8List.fromList(res.data ?? const []);
    await storage.saveFile(audioKey(audioId, bookId, chapter), mp3);
    await storage.saveFile(
      timingKey(audioId, bookId, chapter),
      Uint8List.fromList(utf8.encode(jsonEncode(data.toJson()))),
    );
    return data;
  }
}
```

- [ ] **Step 4: Jalankan tes, pastikan lulus**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/audio_chapter_service_test.dart
```
Expected: `All tests passed!`

---

## Task 7: AudioStore — ayat aktif, unduh, putar, follow

**Files:**
- Modify: `lib/features/audio_player/audio_store.dart`
- Regenerate: `lib/features/audio_player/audio_store.g.dart`
- Modify: `test/audio_store_test.dart`

- [ ] **Step 1: Tulis tes yang gagal**

Tambahkan ke `test/audio_store_test.dart` (di dalam `main()`), plus import:

```dart
import 'package:alkitab_pwa/core/services/audio_chapter.dart';
import 'package:alkitab_pwa/core/services/audio_chapter_service.dart';
```

```dart
  test('posisi audio memilih ayat aktif', () {
    final service = _FakeAudioService();
    final store = AudioStore(service);
    runInAction(() {
      store.chapterTimings = const [
        VerseTiming(verse: 1, begin: 10, end: 20),
        VerseTiming(verse: 2, begin: 20, end: 35),
      ];
    });

    store.syncPlayerState(
      processingState: ProcessingState.ready,
      playing: true,
      position: const Duration(seconds: 25),
      duration: const Duration(seconds: 35),
    );

    expect(store.activeVerse, 2);
  });

  test('follow audio bisa dihentikan dan dilanjutkan', () {
    final service = _FakeAudioService();
    final store = AudioStore(service);

    store.setFollowAudio(false);
    expect(store.followAudio, isFalse);

    store.resumeFollowing();
    expect(store.followAudio, isTrue);
  });

  test('tanpa service pasal, prepareChapter gagal dengan pesan', () async {
    final service = _FakeAudioService();
    final store = AudioStore(service);

    final ok = await store.prepareChapter(
      translationId: 'tb',
      bookId: 1,
      chapter: 1,
    );

    expect(ok, isFalse);
    expect(store.error, isNotNull);
  });
```

- [ ] **Step 2: Jalankan tes, pastikan gagal**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/audio_store_test.dart
```
Expected: FAIL `No named parameter chapterTimings` / `prepareChapter not defined`.

- [ ] **Step 3: Implementasi di `AudioStore`**

Tambahkan import:

```dart
import '../../core/services/audio_chapter.dart';
import '../../core/services/audio_chapter_service.dart';
```

Ubah constructor:

```dart
  _AudioStore(this.service, {this.chapters});
```

Tambahkan field + observable setelah `final AudioService service;`:

```dart
  /// Layanan pasal audio; null pada tes yang tidak menguji unduhan.
  final AudioChapterService? chapters;

  /// Audio id versi yang sedang dipakai.
  String audioId = '';

  List<VerseTiming> chapterTimings = const [];
```

Tambahkan observable setelah `@observable String? currentKey;`:

```dart
  @observable
  int activeVerse = 0;

  @observable
  bool followAudio = true;

  @observable
  bool downloading = false;

  @observable
  double downloadProgress = 0;

  @observable
  int activeBookId = 0;

  @observable
  int activeChapter = 0;
```

Di `init()`, ubah listener `positionStream` menjadi:

```dart
      service.player.positionStream.listen((p) {
        runInAction(() {
          position = p;
          _syncActiveVerse(p);
        });
      }),
```

Di `syncPlayerState`, setelah `this.position = ...` tambahkan:

```dart
    _syncActiveVerse(this.position);
```

Tambahkan method setelah `syncPlayerState`:

```dart
  void _syncActiveVerse(Duration p) {
    activeVerse = verseAt(p, chapterTimings) ?? 0;
  }

  @action
  void setFollowAudio(bool value) => followAudio = value;

  @action
  void resumeFollowing() => followAudio = true;
```

Tambahkan `@action Future<bool> prepareChapter(...)` sebelum `playChapter`:

```dart
  /// Pastikan mp3 + timing pasal ada di perangkat; unduh sekali bila belum.
  @action
  Future<bool> prepareChapter({
    required String translationId,
    required int bookId,
    required int chapter,
  }) async {
    error = null;
    final service = chapters;
    if (service == null) {
      error = 'Audio pasal belum tersedia.';
      return false;
    }
    final source = await service.sourceFor(translationId);
    if (source == null || !source.hasTimings) {
      error = 'Terjemahan ini belum punya audio.';
      return false;
    }
    audioId = source.audioId;
    final cached = await service.loadCached(
      audioId: source.audioId,
      bookId: bookId,
      chapter: chapter,
    );
    if (cached != null) {
      chapterTimings = cached.verses;
      return true;
    }
    downloading = true;
    downloadProgress = 0;
    try {
      final data = await service.downloadChapter(
        audioId: source.audioId,
        karaokeVersion: source.karaokeVersion,
        bookId: bookId,
        chapter: chapter,
        onProgress: (p) => downloadProgress = p,
      );
      chapterTimings = data.verses;
      return true;
    } catch (_) {
      error = 'Audio gagal diunduh. Periksa koneksi.';
      return false;
    } finally {
      downloading = false;
    }
  }
```

Ganti `playChapter` dengan:

```dart
  @action
  Future<void> playChapter({
    required String translationId,
    required int bookId,
    required int chapter,
  }) async {
    if (!await prepareChapter(
      translationId: translationId,
      bookId: bookId,
      chapter: chapter,
    )) {
      return;
    }
    activeBookId = bookId;
    activeChapter = chapter;
    activeVerse = verseAt(Duration.zero, chapterTimings) ?? 0;
    await playKey(AudioChapterService.audioKey(audioId, bookId, chapter));
  }
```

Di `seekTo`, setelah `position = clamped;` tambahkan:

```dart
    _syncActiveVerse(clamped);
```

- [ ] **Step 4: Regenerate mobx**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && dart run build_runner build --delete-conflicting-outputs
```
Expected: `Succeeded`.

- [ ] **Step 5: Jalankan tes, pastikan lulus**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/audio_store_test.dart
```
Expected: `All tests passed!`

---

## Task 8: VerseRow — gaya ayat aktif

**Files:**
- Modify: `lib/shared/widgets/verse_row.dart`

- [ ] **Step 1: Tambah prop `active`**

Di constructor dan field `VerseRow`, tambahkan `this.active = false,` dan:

```dart
  /// Ayat yang sedang dibacakan audio.
  final bool active;
```

Ganti perhitungan `bg`:

```dart
    final bg = active
        ? AppTokens.selectedBgOf(context)
        : highlighted
        ? (dark ? AppTokens.accent : (highlightColor ?? AppTokens.highlight))
        : selected
        ? AppTokens.selectedBgOf(context)
        : AppTokens.surfaceOf(context);
```

Ganti `child: Container(color: bg, ...)` menjadi:

```dart
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: active
              ? const Border(
                  left: BorderSide(color: AppTokens.primary, width: 3),
                )
              : null,
        ),
```

- [ ] **Step 2: Analyze**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter analyze lib/shared/widgets/verse_row.dart
```
Expected: `No issues found!`

---

## Task 9: VerseList — sorot + auto-scroll + hentikan saat gulir manual

**Files:**
- Modify: `lib/features/reader/verse_list.dart`
- Modify: `test/reader_test.dart`

- [ ] **Step 1: Tambah prop**

Di constructor `VerseList`, tambahkan:

```dart
    this.activeVerse = 0,
    this.followAudio = true,
    this.onFollowAudio,
```

Tambahkan field:

```dart
  /// Nomor ayat yang sedang dibacakan (0 = tidak ada).
  final int activeVerse;

  /// Gulir otomatis mengikuti ayat aktif.
  final bool followAudio;

  /// Dipanggil saat pengguna menggulir manual (untuk berhenti mengikuti).
  final void Function(bool follow)? onFollowAudio;
```

- [ ] **Step 2: Auto-scroll ayat aktif**

Tambahkan state di `_VerseListState`:

```dart
  int _lastActiveVerse = 0;
  bool _wasFollowing = true;
```

Di `didUpdateWidget`, setelah blok fokus yang ada, tambahkan:

```dart
    final activeChanged = widget.activeVerse != _lastActiveVerse;
    final followChanged = widget.followAudio && !_wasFollowing;
    _wasFollowing = widget.followAudio;
    if (widget.followAudio && (activeChanged || followChanged)) {
      _lastActiveVerse = widget.activeVerse;
      _scheduleActiveReveal();
    } else if (!widget.followAudio) {
      _lastActiveVerse = widget.activeVerse;
    }
```

Tambahkan method:

```dart
  void _scheduleActiveReveal() {
    if (widget.activeVerse <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.followAudio) return;
      final id = widget.verses
          .where((v) => v.verse == widget.activeVerse)
          .map((v) => v.id)
          .firstOrNull;
      final target = id == null ? null : _keys[id]?.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.35,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }
```

Di `_onScroll`, tambahkan di awal:

```dart
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      widget.onFollowAudio?.call(false);
    }
```

Di `itemBuilder`, tambahkan `active: v.verse == widget.activeVerse,` pada `VerseRow`.

- [ ] **Step 3: Tambah tes widget**

Tambahkan ke `test/reader_test.dart` (di dalam `main()`):

```dart
  testWidgets('ayat aktif memakai penanda audio', (tester) async {
    const rows = [
      VerseRow(id: 40005001, bookId: 40, chapter: 5, verse: 1, verseText: 'a'),
      VerseRow(id: 40005002, bookId: 40, chapter: 5, verse: 2, verseText: 'b'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VerseList(
            verses: rows,
            activeVerse: 2,
            followAudio: false,
            highlightColorOf: (_) => null,
            isSelected: (_) => false,
            onTapVerse: (_) {},
          ),
        ),
      ),
    );
    final active = tester.widget<ui.VerseRow>(find.byType(ui.VerseRow).last);
    expect(active.active, isTrue);
  });
```

- [ ] **Step 4: Jalankan tes**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test test/reader_test.dart
```
Expected: `All tests passed!`

---

## Task 10: ReaderScreen + AudioSheet wiring

**Files:**
- Modify: `lib/features/reader/reader_screen.dart`
- Modify: `lib/features/audio_player/audio_sheet.dart`
- Modify: `lib/core/bootstrap.dart`

- [ ] **Step 1: Hubungkan reader ke state audio**

Di `reader_screen.dart`, di dalam `Observer` sebelum `return Scaffold(`, tambahkan:

```dart
        final audioHere =
            scope.audio.activeBookId == bible.bookId &&
            scope.audio.activeChapter == bible.chapter;
```

Pada `VerseList(...)` tambahkan:

```dart
                                  activeVerse: audioHere
                                      ? scope.audio.activeVerse
                                      : 0,
                                  followAudio: scope.audio.followAudio,
                                  onFollowAudio: scope.audio.setFollowAudio,
```

- [ ] **Step 2: Rakit `AudioChapterService` di bootstrap**

Di `lib/core/bootstrap.dart`, tambahkan import:

```dart
import 'services/audio_chapter_service.dart';
```

Sebelum `final deps = AppDeps(`, tambahkan:

```dart
  final chapters = AudioChapterService(client, storage, manager.user);
```

Ubah `audio: AudioStore(audioService),` menjadi:

```dart
    audio: AudioStore(audioService, chapters: chapters),
```

- [ ] **Step 3: AudioSheet — unduh, ayat aktif, ikuti**

Di `audio_sheet.dart`, ganti blok `GestureDetector(onTap: ... play ...)` dengan memakai `playChapter` baru:

```dart
                onTap: () async {
                  final key =
                      AudioChapterService.audioKey(
                        store.audioId,
                        scope.bible.bookId,
                        scope.bible.chapter,
                      );
                  final ended =
                      store.completed ||
                      (store.duration > Duration.zero &&
                          store.position >= store.duration);
                  if (ended) {
                    await store.toggleKey(key, mime: 'audio/mpeg');
                  } else if (store.currentKey != key) {
                    await store.playChapter(
                      translationId: scope.downloads.activeTranslation,
                      bookId: scope.bible.bookId,
                      chapter: scope.bible.chapter,
                    );
                  } else {
                    await store.toggle();
                  }
                },
```

Tambahkan import:

```dart
import '../../core/services/audio_chapter_service.dart';
```

Ganti `SheetAction` "Unduh audio pasal" dengan:

```dart
          if (store.downloading)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.space8),
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: store.downloadProgress > 0
                        ? store.downloadProgress
                        : null,
                    minHeight: 6,
                    backgroundColor: AppTokens.primarySoft,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    store.downloadProgress > 0
                        ? 'Mengunduh ${(store.downloadProgress * 100).round()}%'
                        : 'Mengunduh audio…',
                    style: AppText.meta11,
                  ),
                ],
              ),
            )
          else
            SheetAction(
              icon: Icons.download_outlined,
              label: 'Unduh audio pasal',
              onTap: () async {
                final ok = await store.prepareChapter(
                  translationId: scope.downloads.activeTranslation,
                  bookId: scope.bible.bookId,
                  chapter: scope.bible.chapter,
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'Audio pasal siap diputar offline.'
                          : (store.error ?? 'Audio gagal diunduh.'),
                    ),
                  ),
                );
              },
            ),
          SheetAction(
            icon: Icons.my_location,
            label: store.followAudio
                ? 'Ikuti audio: aktif'
                : 'Ikuti audio: nonaktif',
            onTap: () => store.setFollowAudio(!store.followAudio),
          ),
          if (store.activeVerse > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.space4),
              child: Text(
                'Sedang dibacakan: ayat ${store.activeVerse}',
                style: AppText.meta11.copyWith(color: AppTokens.primary),
              ),
            ),
```

- [ ] **Step 4: Jalankan analyze + tes terkait**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter analyze lib test && flutter test test/reader_test.dart test/audio_store_test.dart test/mockup_smoke_test.dart
```
Expected: tidak ada error; tes lulus.

---

## Task 11: Verifikasi penuh + build web

**Files:** tidak ada perubahan kode.

- [ ] **Step 1: Backend tests**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-api && python3 -m unittest discover -s tests -v
```
Expected: semua lulus.

- [ ] **Step 2: Seluruh suite Flutter**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter test
```
Expected: `All tests passed!`

- [ ] **Step 3: Build web release**

Run:
```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter build web --release
```
Expected: `✓ Built build/web`.

- [ ] **Step 4: Uji manual (jalankan app)**

Jalankan backend lalu app:

```bash
cd /Users/vendywira/Code/alkitab/alkitab-api && python3 app.py
```

di terminal lain:

```bash
cd /Users/vendywira/Code/alkitab/alkitab-pwa && flutter run -d chrome --dart-define=API_BASE=http://127.0.0.1:5000
```

Cek:
1. Buka Kejadian 1 → aksi ayat → Dengar → Unduh audio pasal → progress muncul.
2. Tekan putar → ayat 1 tersorot sekitar detik 30, lalu sorotan berpindah ayat.
3. Gulir manual → auto-scroll berhenti; toggle "Ikuti audio" melanjutkan.
4. Matikan jaringan, muat ulang halaman, putar lagi → audio + sorotan tetap jalan dari cache.
5. Buka pasal yang belum diunduh saat offline → muncul pesan unduh.

---

## Self-review

- Spec "endpoint timings + cache disk" → Task 1.
- Spec "manifest audio + DB AudioSources" → Task 2, 5.
- Spec "model timing + verseAt" → Task 3.
- Spec "ApiClient" → Task 4.
- Spec "AudioChapterService unduh/cache/kunci" → Task 6.
- Spec "AudioStore ayat aktif/follow/unduh" → Task 7.
- Spec "VerseRow aktif" → Task 8.
- Spec "VerseList auto-scroll + hentikan manual" → Task 9.
- Spec "Reader + AudioSheet" → Task 10.
- Spec "Tes + build" → Task 11.
- Kesamaan nama: `audioKey`/`timingKey` konsisten di Task 6/7/10; `prepareChapter`/`playChapter` konsisten; `ManifestAudio` dipakai Task 4/5.
- Tidak ada placeholder.
```
