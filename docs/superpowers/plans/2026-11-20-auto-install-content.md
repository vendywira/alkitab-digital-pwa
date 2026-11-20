# Auto-install TB saat pertama dibuka — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Peluncuran pertama mengunduh paket TB dari `/api/manifest`, memakainya sebagai
DB konten drift, lalu semua peluncuran berikutnya jalan offline tanpa seed.

**Architecture:** Byte `alkitab_content.db` dari ZIP diserahkan langsung ke drift:
`DriftWebOptions.initializeDatabase` di web, file `<documents>/<name>.sqlite` di native
(ditulis lewat helper conditional-import). Tidak ada parsing SQLite dan tidak ada impor
baris. Satu widget `BootGate` menahan aplikasi sampai paket valid terbuka.

**Tech Stack:** Flutter 3.35, drift 2.31 + drift_flutter 0.2.8, dio, archive, mobx,
shared_preferences, path_provider.

**Spec:** `docs/superpowers/specs/2026-11-20-auto-install-content-design.md`

## Global Constraints

- Nama DB konten: `alkitab_content_pkg<version>` (prefix `_pkg` supaya DB seed lama
  `alkitab_content_v1` yang mungkin masih ada di mesin dev tidak bentrok).
- Key penyimpanan paket: `content_v<version>.db` (sudah dipakai `DownloadService`).
- Ambang validasi konten: `books == 66` dan `verses >= 30000` (TB asli 31.102 ayat).
- `content_version` di `SharedPreferences` = versi paket yang **aktif**, default `0`.
- Tidak ada fallback seed kalau unduhan gagal: layar unduh + tombol "Coba lagi".
- Tanpa dependency baru.
- `swapContentVersion` tetap ada dan perilakunya tidak berubah
  (`test/sync_swap_test.dart` wajib tetap hijau).

## Review Focus

- Unduhan putus di tengah → tidak boleh ada paket/`content_version` setengah jadi.
- Checksum/ukuran ZIP tidak cocok → paket ditolak, aplikasi tetap di layar unduh.
- Paket rusak tapi lolos checksum (DB kosong/terpotong) → terdeteksi ambang 30.000 ayat.
- Peluncuran kedua tanpa jaringan → masuk tanpa menyentuh `/api/manifest`.
- Server versi lebih tua dari paket aktif → pointer tidak boleh turun.

---

### Task 1: `ContentDb.verseCount()`

**Files:**
- Modify: `lib/core/db/content_db.dart`
- Test: `test/content_db_test.dart`

**Interfaces:**
- Consumes: `ContentDb` (drift) yang sudah ada.
- Produces: `Future<int> ContentDb.verseCount()`.

- [ ] **Step 1: Tulis test yang gagal** — tambahkan di `test/content_db_test.dart`:

```dart
test('verseCount menghitung baris verses', () async {
  final db = ContentDb(NativeDatabase.memory());
  await SeedService.seedContent(db);
  expect(await db.verseCount(), greaterThan(0));
  await db.close();
});
```

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `flutter test test/content_db_test.dart`
Expected: FAIL — `The method 'verseCount' isn't defined for the type 'ContentDb'`

- [ ] **Step 3: Implementasi** di `lib/core/db/content_db.dart`:

```dart
Future<int> verseCount() async {
  final row = await customSelect('SELECT COUNT(*) AS c FROM verses').getSingle();
  return row.read<int>('c');
}
```

- [ ] **Step 4: Jalankan, pastikan lolos**

Run: `flutter test test/content_db_test.dart`
Expected: All tests passed

- [ ] **Step 5: Commit**

```bash
git add lib/core/db/content_db.dart test/content_db_test.dart
git commit -m "feat(db): verseCount untuk validasi paket konten"
```

---

### Task 2: `content_package.dart` — simpan/ambil paket per versi

**Files:**
- Create: `lib/core/services/content_package.dart`
- Test: `test/content_package_test.dart`

**Interfaces:**
- Consumes: `StorageService`, `SharedPreferences`.
- Produces:
  - `const String contentVersionKey = 'content_version'`
  - `String packageKey(int version)` → `'content_v$version.db'`
  - `Future<int> activeContentVersion(SharedPreferences prefs)` → nilai pref, `0` kalau belum ada
  - `Future<Uint8List?> activePackage(SharedPreferences prefs, StorageService storage)`
  - `Future<void> savePackage(SharedPreferences prefs, StorageService storage, int version, Uint8List bytes)` — simpan byte lalu set pref

- [ ] **Step 1: Tulis test yang gagal** — `test/content_package_test.dart`:

```dart
import 'dart:typed_data';

import 'package:alkitab_pwa/core/services/content_package.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tanpa paket: versi 0 dan null', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(await activeContentVersion(prefs), 0);
    expect(await activePackage(prefs, MemoryStorage()), isNull);
  });

  test('savePackage menaikkan pointer dan bisa dibaca lagi', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = MemoryStorage();
    final bytes = Uint8List.fromList([1, 2, 3]);

    await savePackage(prefs, storage, 2, bytes);

    expect(await activeContentVersion(prefs), 2);
    expect((await activePackage(prefs, storage))!.toList(), [1, 2, 3]);
    expect(storage.files.containsKey('content_v2.db'), isTrue);
  });

  test('pointer tidak turun kalau bukan paket aktif', () async {
    SharedPreferences.setMockInitialValues({'content_version': 5});
    final prefs = await SharedPreferences.getInstance();
    await savePackage(prefs, MemoryStorage(), 4, Uint8List.fromList([9]));
    expect(await activeContentVersion(prefs), 5);
  });
}
```

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `flutter test test/content_package_test.dart`
Expected: FAIL — `Error: Couldn't resolve the package 'alkitab_pwa/core/services/content_package.dart'`

- [ ] **Step 3: Implementasi** `lib/core/services/content_package.dart`:

```dart
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'storage_service.dart';

const String contentVersionKey = 'content_version';

String packageKey(int version) => 'content_v$version.db';

Future<int> activeContentVersion(SharedPreferences prefs) async =>
    prefs.getInt(contentVersionKey) ?? 0;

Future<Uint8List?> activePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version <= 0) return null;
  return storage.readFile(packageKey(version));
}

/// Dipakai dua arah: saat menerima versi lebih baru dari server, dan saat
/// menurunkan paket hasil instalasi. Pointer tidak pernah turun.
Future<void> savePackage(
  SharedPreferences prefs,
  StorageService storage,
  int version,
  Uint8List bytes,
) async {
  await storage.saveFile(packageKey(version), bytes);
  final current = await activeContentVersion(prefs);
  if (version > current) await prefs.setInt(contentVersionKey, version);
}

/// Paket versi lain dibiarkan: `StorageService` tidak punya operasi list,
/// dan sisa file tidak pernah dibaca. Hapus manual kalau storage penuh.
Future<void> clearActivePackage(
  SharedPreferences prefs,
  StorageService storage,
) async {
  final version = await activeContentVersion(prefs);
  if (version > 0) await storage.deleteFile(packageKey(version));
  await prefs.setInt(contentVersionKey, 0);
}
```

- [ ] **Step 4: Jalankan, pastikan lolos**

Run: `flutter test test/content_package_test.dart`
Expected: All tests passed (3 tests)

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/content_package.dart test/content_package_test.dart
git commit -m "feat(package): simpan dan ambil paket konten per versi"
```

---

### Task 3: `DbManager.open` menerima paket, seed dihapus dari jalur boot

**Files:**
- Create: `lib/core/db/package_file.dart`, `lib/core/db/package_file_native.dart`, `lib/core/db/package_file_stub.dart`
- Modify: `lib/core/db/db_manager.dart`
- Test: `test/db_manager_package_test.dart`

**Interfaces:**
- Consumes: `content_package.dart` (Task 2), `content_db.dart` (Task 1).
- Produces:
  - `String contentDbName(int version)` → `'alkitab_content_pkg$version'`
  - `Future<DbManager> DbManager.open(SharedPreferences prefs, {required int version, Uint8List? package})`
  - helper conditional-import: `Future<void> writePackageIfAbsent(String dbName, Uint8List bytes)`
    (native: tulis `<documents>/<dbName>.sqlite` kalau belum ada; web: no-op)

- [ ] **Step 1: Tulis test yang gagal** — `test/db_manager_package_test.dart`:

```dart
import 'package:alkitab_pwa/core/db/db_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('contentDbName memakai prefix pkg', () {
    expect(contentDbName(3), 'alkitab_content_pkg3');
  });
}
```

Catatan untuk implementer: test ini hanya mengunci penamaan DB. Penyambungan byte
paket ke drift tidak bisa diuji di VM (`driftDatabase` selalu membuka file nyata),
jadi verifikasinya manual di Task 4 Step 5–6.

- [ ] **Step 2: Jalankan, pastikan gagal**

Run: `flutter test test/db_manager_package_test.dart`
Expected: FAIL — `Method not found: 'contentDbName'`

- [ ] **Step 3: Implementasi helper file** — `lib/core/db/package_file.dart`:

```dart
export 'package_file_stub.dart'
    if (dart.library.io) 'package_file_native.dart';
```

`lib/core/db/package_file_stub.dart`:

```dart
import 'dart:typed_data';

/// Web tidak punya file DB: byte paket diserahkan lewat
/// `DriftWebOptions.initializeDatabase`.
Future<void> writePackageIfAbsent(String dbName, Uint8List bytes) async {}
```

`lib/core/db/package_file_native.dart`:

```dart
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// drift_flutter membuka `<documents>/<dbName>.sqlite`. Isi file itu dengan
/// byte paket hanya kalau belum ada, supaya data lokal tidak tertimpa.
Future<void> writePackageIfAbsent(String dbName, Uint8List bytes) async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File(p.join(dir.path, '$dbName.sqlite'));
  if (await file.exists()) return;
  await file.writeAsBytes(bytes, flush: true);
}
```

- [ ] **Step 4: Implementasi `DbManager`** — ganti isi `lib/core/db/db_manager.dart`
  bagian `open` dan `_open`:

```dart
static String contentDbName(int version) => 'alkitab_content_pkg$version';

static Future<DbManager> open(
  SharedPreferences prefs, {
  required int version,
  Uint8List? package,
}) async {
  final name = contentDbName(version);
  if (package != null) await writePackageIfAbsent(name, package);

  final content = ContentDb(_open(name, package: package));
  final user = UserDb(_open('user_data', package: null));

  final manager = DbManager._(content, user, version);
  final store = HighlightStore(user, content);
  await store.seedDemo();
  return manager;
}

static QueryExecutor _open(String name, {Uint8List? package}) => driftDatabase(
      name: name,
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
        initializeDatabase: package == null ? null : () async => package,
      ),
    );
```

Hapus `downloadedKey`, blok `SeedService.seedContent`, dan import `seed.dart` /
`shared_preferences` yang jadi tidak terpakai dari file ini (tambahkan
`import 'dart:typed_data';` dan `import 'package:flutter/foundation.dart'` bila perlu).

- [ ] **Step 5: Jalankan, pastikan lolos**

Run: `flutter test test/db_manager_package_test.dart`
Expected: All tests passed (2 tests)

- [ ] **Step 6: Sesuaikan pemanggil lama** — `test/harness.dart` masih memakai
  `DbManager`/seed sendiri; pastikan `flutter test` penuh hijau setelah Task 4
  (pemanggil `DbManager.open` hanya `lib/main.dart`).

- [ ] **Step 7: Commit**

```bash
git add lib/core/db/db_manager.dart lib/core/db/package_file*.dart test/db_manager_package_test.dart
git commit -m "feat(db): buka DB konten dari paket unduhan, buang seed dari boot"
```

---

### Task 4: `boot_gate.dart` + `main.dart` — unduh saat pertama dibuka

**Files:**
- Create: `lib/app/boot_gate.dart`, `lib/core/bootstrap.dart`
- Modify: `lib/main.dart`

**Interfaces:**
- Consumes: `activePackage`, `savePackage`, `clearActivePackage`, `packageKey`,
  `DbManager.open(prefs, version:, package:)`, `ApiClient.manifest()`,
  `DownloadService.downloadContent(manifest, onProgress:)`.
- Produces:
  - `Future<AppDeps> bootstrap(SharedPreferences prefs, StorageService storage, {void Function(double, String)? onProgress})`
  - `class BootGate extends StatefulWidget` dengan `prefs`, `storage`, `onDeps(AppDeps)`.

- [ ] **Step 1: Implementasi `lib/core/bootstrap.dart`**

Bentuk akhir file (semua bagian wajib ada):

```dart
class ContentInstallException implements Exception {
  const ContentInstallException(this.message);
  final String message;
  @override
  String toString() => message;
}

Future<AppDeps> bootstrap(
  SharedPreferences prefs,
  StorageService storage, {
  void Function(double progress, String message)? onProgress,
}) async {
  final api = ApiClient();
  var version = await activeContentVersion(prefs);
  var package = await activePackage(prefs, storage);

  if (package == null) {
    onProgress?.call(0, 'Mengambil informasi paket…');
    final manifest = await api.manifest();
    final ok = await DownloadService(api, storage).downloadContent(
      manifest,
      onProgress: (p) => onProgress?.call(p, 'Mengunduh Alkitab TB…'),
    );
    if (!ok) throw const ContentInstallException('Unduhan gagal.');
    await savePackage(prefs, storage, manifest.version,
        (await storage.readFile(packageKey(manifest.version)))!);
    version = await activeContentVersion(prefs);
    package = await activePackage(prefs, storage);
  }

  onProgress?.call(1, 'Membuka Alkitab…');
  final manager = await DbManager.open(prefs, version: version, package: package);
  final books = (await manager.content.allBooks()).length;
  final verses = await manager.content.verseCount();
  if (books != 66 || verses < 30000) {
    await manager.close();
    await clearActivePackage(prefs, storage);
    throw ContentInstallException(
        'Paket tidak lengkap ($books kitab, $verses ayat).');
  }
  ... // bangun store + AppDeps seperti main.dart sekarang
}
```

- [ ] **Step 2: Implementasi `lib/app/boot_gate.dart`** — widget stateful:
  `initState` menjalankan `bootstrap(...)`, menampilkan `LinearProgressIndicator`
  + pesan progres; sukses → `widget.onDeps(deps)`; gagal → teks galat + tombol
  **Coba lagi** yang mengulang `bootstrap`. Tanpa tombol lewati.
  Teks layar: judul `Menyiapkan Alkitab`, pesan default `Mengunduh Alkitab TB…`,
  galat `Gagal menyiapkan Alkitab. Periksa koneksi lalu coba lagi.`

- [ ] **Step 3: Ubah `lib/main.dart`** — `main()` hanya:

```dart
WidgetsFlutterBinding.ensureInitialized();
GoogleFonts.config.allowRuntimeFetching = false;
final prefs = await SharedPreferences.getInstance();
final storage = DbStorageService();
runApp(BootGate(prefs: prefs, storage: storage, onDeps: (deps) {
  final onboardingDone = prefs.getBool('onboarding_done') ?? false;
  runApp(AlkitabApp(
    deps: deps,
    router: createRouter(onboardingDone ? '/baca' : '/onboarding'),
  ));
}));
```

- [ ] **Step 4: Analisis statis**

Run: `flutter analyze lib test`
Expected: `No issues found!`

- [ ] **Step 5: Uji manual (Chrome)** — backend jalan:

```bash
cd ../alkitab-api && .venv/bin/python app.py
cd ../alkitab-pwa && flutter run -d chrome --dart-define=API_BASE=http://127.0.0.1:5000
```

Expected: layar unduh dengan progres → masuk `/onboarding` → buka Kejadian 1,
Mazmur 119, Wahyu 22 (ayat terakhir ada). Cek `searchVerses('kasih')` menemukan
ayat di luar 4 kitab seed.

- [ ] **Step 6: Uji offline** — hentikan backend, buka ulang aplikasi (Chrome:
  reload). Expected: langsung masuk tanpa layar unduh, ayat tetap tampil.

- [ ] **Step 7: Commit**

```bash
git add lib/main.dart lib/app/boot_gate.dart lib/core/bootstrap.dart
git commit -m "feat(boot): unduh TB otomatis saat pertama dibuka"
```

---

### Task 5: Sinkron versi baru + pesan UI

**Files:**
- Modify: `lib/core/services/sync_service.dart`, `lib/features/sync/sync_store.dart`

**Interfaces:**
- Consumes: Task 2 & 3.
- Produces: `SyncService.checkAndApply` memakai `savePackage`; `SyncOutcome` tidak berubah.

- [ ] **Step 1: Ubah `checkAndApply`** — setelah `download.downloadContent(...)` sukses,
  baca byte paket dan panggil `savePackage(prefs, storage, manifest.version, bytes)`;
  pakai `swapContentVersion(prefs, candidate: manifest.version, validate: (v) async => await storage.readFile(packageKey(v)) != null)`.
  `SyncService` mendapat parameter `StorageService storage` di konstruktor.
  Syarat turun tidak berubah: `manifest.version <= local` → `upToDate` / `serverOlder`.

- [ ] **Step 2: Ubah pesan** di `lib/features/sync/sync_store.dart` untuk
  `SyncOutcome.downloaded` menjadi
  `'Paket baru tersimpan. Aktif saat aplikasi dibuka ulang.'`

- [ ] **Step 3: Perbarui pemanggil** — `main.dart`/`bootstrap.dart` membuat
  `SyncService(api, downloadService, manager.user, prefs, storage)`.

- [ ] **Step 4: Jalankan test**

Run: `flutter test test/sync_swap_test.dart test/mockup_smoke_test.dart`
Expected: All tests passed

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/sync_service.dart lib/features/sync/sync_store.dart lib/core/bootstrap.dart
git commit -m "feat(sync): versi baru disimpan dan aktif saat aplikasi dibuka ulang"
```

---

### Task 6: Izin Android + `user_version` di backend

**Files:**
- Modify: `android/app/src/main/AndroidManifest.xml`, `android/app/src/debug/AndroidManifest.xml`
- Modify: `../alkitab-api/build_content.py`

**Interfaces:**
- Consumes: skema `schema_content.sql` (tanpa perubahan).
- Produces: ZIP baru dengan `PRAGMA user_version = 1` supaya drift tidak migrasi 0→1.

- [ ] **Step 1: Android** — `<uses-permission android:name="android.permission.INTERNET"/>`
  di `main/AndroidManifest.xml`; `android:usesCleartextTraffic="true"` pada tag
  `<application>` **hanya** di `debug/AndroidManifest.xml`.

- [ ] **Step 2: Backend** — di `build_content.py`, setelah `db.executescript(...)`
  tambahkan `db.execute("PRAGMA user_version = 1")`.

- [ ] **Step 3: Rebuild backend**

```bash
cd ../alkitab-api && .venv/bin/python build_content.py --version 1 --force && .venv/bin/python test_pipeline.py
```

- [ ] **Step 4: Cek schema version**

Run: `sqlite3 ../alkitab-api/data/output/alkitab_content.db "PRAGMA user_version;"`
Expected: `1`

- [ ] **Step 5: Uji Android emulator**

```bash
flutter run -d emulator-5554 --dart-define=API_BASE=http://10.0.2.2:5000
```

Expected: layer unduh muncul, selesai, ayat tampil; matikan backend lalu buka ulang
aplikasi → tetap bisa baca.

- [ ] **Step 6: Commit**

```bash
git add android/app/src/main/AndroidManifest.xml android/app/src/debug/AndroidManifest.xml
git commit -m "chore(android): izin internet + cleartext untuk dev"
```
