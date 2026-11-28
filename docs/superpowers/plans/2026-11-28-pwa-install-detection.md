# PWA Install: Deteksi OS dan Sembunyikan Setelah Terpasang — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deteksi platform dan status terpasang, tampilkan tombol install yang tepat (prompt Android, tutorial iOS, tidak ada di desktop), sembunyikan setelah terpasang.

**Architecture:** Perluas service `pwa_install` (kondisional web/stub) dengan `PwaPlatform` dan `ValueNotifier<bool> pwaInstalled`. Onboarding dan Setelan membaca nilai itu lewat `ValueListenableBuilder`, dengan parameter opsional untuk test di VM. Satu helper `installOrGuide` dipakai kedua layar.

**Tech Stack:** Flutter, `package:web` + `dart:js_interop`, widget test Flutter.

**Spec:** `docs/superpowers/specs/2026-11-28-pwa-install-detection-design.md`

**Branch:** `feature/pwa-install-detection` (sudah dibuat, spec sudah di-commit).

---

### Task 1: API deteksi platform dan status terpasang

**Files:**
- Create: `test/pwa_install_test.dart`
- Modify: `lib/core/services/pwa_install_stub.dart`
- Modify: `lib/core/services/pwa_install_web.dart`

- [ ] **Step 1: Tulis test yang gagal**

`test/pwa_install_test.dart`:

```dart
import 'package:alkitab_pwa/core/services/pwa_install.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('di luar web: desktop, belum terpasang, tanpa prompt', () async {
    expect(pwaPlatform, PwaPlatform.desktop);
    expect(pwaInstalled.value, isFalse);
    expect(canInstall, isFalse);
    expect(await promptInstall(), isFalse);
  });
}
```

- [ ] **Step 2: Jalankan test, pastikan gagal**

Run: `flutter test test/pwa_install_test.dart`
Expected: FAIL — `pwaPlatform isn't defined` / `PwaPlatform` tidak ditemukan.

- [ ] **Step 3: Implementasi stub**

Ganti seluruh `lib/core/services/pwa_install_stub.dart` dengan:

```dart
import 'package:flutter/foundation.dart';

enum PwaPlatform { android, ios, desktop }

/// Di luar web selalu desktop; tidak ada instalasi browser.
PwaPlatform get pwaPlatform => PwaPlatform.desktop;

/// Tidak pernah terpasang di luar web.
final ValueNotifier<bool> pwaInstalled = ValueNotifier<bool>(false);

bool get canInstall => false;

void initPwaInstall() {}

Future<bool> promptInstall() async => false;
```

- [ ] **Step 4: Implementasi web**

Ganti seluruh `lib/core/services/pwa_install_web.dart` dengan:

```dart
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

enum PwaPlatform { android, ios, desktop }

/// Platform dari user agent. iPadOS modern melaporkan "Macintosh" tetapi
/// punya lebih dari satu titik sentuh.
PwaPlatform get pwaPlatform {
  final ua = web.window.navigator.userAgent.toLowerCase();
  final iPadOs =
      ua.contains('macintosh') && web.window.navigator.maxTouchPoints > 1;
  if (ua.contains('iphone') ||
      ua.contains('ipad') ||
      ua.contains('ipod') ||
      iPadOs) {
    return PwaPlatform.ios;
  }
  if (ua.contains('android')) return PwaPlatform.android;
  return PwaPlatform.desktop;
}

/// `true` bila aplikasi berjalan sebagai PWA terpasang.
final ValueNotifier<bool> pwaInstalled = ValueNotifier<bool>(false);

bool _isStandalone() {
  if (web.window.matchMedia('(display-mode: standalone)').matches) return true;
  final iosStandalone =
      web.window.navigator.getProperty('standalone'.toJS)?.dartify();
  return iosStandalone == true;
}

/// Event `beforeinstallprompt` disimpan agar bisa dipicu dari tombol.
JSObject? _promptEvent;

bool get canInstall => _promptEvent != null;

void initPwaInstall() {
  pwaInstalled.value = _isStandalone();
  web.window.addEventListener(
    'beforeinstallprompt',
    ((web.Event event) {
      // Tahan banner otomatis; instalasi hanya lewat tombol kita.
      event.preventDefault();
      _promptEvent = event as JSObject;
    }).toJS,
  );
  web.window.addEventListener(
    'appinstalled',
    ((web.Event _) {
      pwaInstalled.value = true;
      _promptEvent = null;
    }).toJS,
  );
}

/// Tampilkan dialog instalasi bawaan browser.
///
/// `false` berarti browser tidak menyediakan prompt (mis. iOS Safari, sudah
/// terpasang, atau kebijakan browser) — tampilkan panduan manual.
Future<bool> promptInstall() async {
  final event = _promptEvent;
  if (event == null) return false;
  _promptEvent = null;
  try {
    final result = event.callMethod('prompt'.toJS);
    if (result != null) {
      await (result as JSPromise<JSAny?>).toDart;
    }
    return true;
  } catch (_) {
    return false;
  }
}
```

- [ ] **Step 5: Jalankan test, pastikan lulus**

Run: `flutter test test/pwa_install_test.dart`
Expected: PASS (1 test).

- [ ] **Step 6: Analyze file yang berubah**

Run: `dart analyze lib/core/services/pwa_install_web.dart lib/core/services/pwa_install_stub.dart test/pwa_install_test.dart`
Expected: `No issues found!`

- [ ] **Step 7: Commit**

```bash
git add lib/core/services/pwa_install_stub.dart lib/core/services/pwa_install_web.dart test/pwa_install_test.dart
git commit -m "feat(pwa): deteksi platform dan status terpasang"
```

---

### Task 2: Helper `installOrGuide`

**Files:**
- Create: `lib/features/onboarding/install_action.dart`

- [ ] **Step 1: Tulis helper**

```dart
import 'package:flutter/material.dart';

import '../../core/services/pwa_install.dart';
import 'install_guide_sheet.dart';

/// Android: prompt bawaan browser, fallback panduan manual.
/// iOS: selalu panduan manual (tidak ada prompt API).
Future<void> installOrGuide(BuildContext context, PwaPlatform platform) async {
  if (platform == PwaPlatform.android) {
    if (await promptInstall()) return;
    if (!context.mounted) return;
    await showInstallGuide(context, ios: false);
    return;
  }
  if (platform == PwaPlatform.ios) {
    await showInstallGuide(context, ios: true);
  }
}
```

- [ ] **Step 2: Analyze**

Run: `dart analyze lib/features/onboarding/install_action.dart`
Expected: `No issues found!`

- [ ] **Step 3: Commit**

```bash
git add lib/features/onboarding/install_action.dart
git commit -m "feat(pwa): helper install atau tampilkan panduan"
```

---

### Task 3: Onboarding adaptif

**Files:**
- Modify: `lib/features/onboarding/onboarding_screen.dart`
- Modify: `test/onboarding_test.dart`

- [ ] **Step 1: Tulis test yang gagal**

Di `test/onboarding_test.dart`, tambah import dan ganti test `'setelah paket siap tiga pilihan platform muncul'` serta dua test install dengan versi berikut. Tambah juga import:

```dart
import 'package:alkitab_pwa/core/services/pwa_install.dart';
```

Pada dua test progres yang sudah ada (`'instalasi pertama menampilkan progres unduhan Alkitab'` dan `'gagal unduh menampilkan pesan dan tombol coba lagi'`), ganti setiap `_choice('open-web')` menjadi `_choice('start-reading')`.

Ganti test `'setelah paket siap tiga pilihan platform muncul'` (dan seluruh isinya) dengan:

```dart
  testWidgets('desktop hanya menampilkan mulai baca', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen(platform: PwaPlatform.desktop)),
    );

    expect(_choice('start-reading'), findsOneWidget);
    expect(find.text('Mulai baca'), findsOneWidget);
    expect(_choice('install-android'), findsNothing);
    expect(_choice('install-ios'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('Android menampilkan tombol pasang aplikasi', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen(platform: PwaPlatform.android)),
    );

    expect(_choice('start-reading'), findsOneWidget);
    expect(_choice('install-android'), findsOneWidget);
    expect(_choice('install-ios'), findsNothing);
    expect(find.text('Pasang aplikasi'), findsOneWidget);
  });

  testWidgets('iOS menampilkan tombol pasang iPhone', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen(platform: PwaPlatform.ios)),
    );

    expect(_choice('install-ios'), findsOneWidget);
    expect(_choice('install-android'), findsNothing);
    expect(find.text('Pasang di iPhone'), findsOneWidget);
  });

  testWidgets('sudah terpasang: tidak ada tombol install di platform apa pun', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    for (final p in [PwaPlatform.android, PwaPlatform.ios]) {
      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(platform: p, installed: true),
        ),
      );

      expect(_choice('start-reading'), findsOneWidget);
      expect(_choice('install-android'), findsNothing, reason: '$p');
      expect(_choice('install-ios'), findsNothing, reason: '$p');
    }
  });
```

Ganti test `'pilihan iOS membuka panduan langkah bergambar'` dengan (perubahan hanya pada pumpWidget):

```dart
  testWidgets('pilihan iOS membuka panduan langkah bergambar', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen(platform: PwaPlatform.ios)),
    );

    await tester.tap(_choice('install-ios'));
    await tester.pumpAndSettle();

    expect(find.textContaining('ikon Bagikan'), findsOneWidget);
    expect(find.textContaining('Tambahkan ke Layar Utama'), findsWidgets);
    expect(find.text('Mengerti'), findsOneWidget);

    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ikon Bagikan'), findsNothing);
  });
```

Ganti test `'pilihan Android tanpa prompt membuka panduan manual'` dengan:

```dart
  testWidgets('pilihan Android tanpa prompt membuka panduan manual', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen(platform: PwaPlatform.android)),
    );

    await tester.tap(_choice('install-android'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Instal aplikasi'), findsWidgets);
    expect(find.text('Mengerti'), findsOneWidget);
  });
```

- [ ] **Step 2: Jalankan test, pastikan gagal**

Run: `flutter test test/onboarding_test.dart`
Expected: FAIL — `OnboardingScreen` belum punya parameter `platform`/`installed`; key `start-reading` tidak ditemukan.

- [ ] **Step 3: Implementasi onboarding**

Di `lib/features/onboarding/onboarding_screen.dart`:

Ganti import `install_guide_sheet.dart` dengan:

```dart
import 'install_action.dart';
```

Tambah konstruktor dan field:

```dart
  const OnboardingScreen({
    super.key,
    this.loading = false,
    this.progress,
    this.message,
    this.error,
    this.onRetry,
    this.platform,
    this.installed,
  });
```

```dart
  /// Override untuk test; `null` berarti baca deteksi global.
  final PwaPlatform? platform;
  final bool? installed;
```

Ganti seluruh method `_choices` dan hapus method `_installAndroid` dengan:

```dart
  /// Satu aksi utama + tombol pasang sesuai platform dan status pasang.
  Widget _choices(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: pwaInstalled,
      builder: (context, liveInstalled, _) {
        final p = platform ?? pwaPlatform;
        final isInstalled = installed ?? liveInstalled;
        final showInstall = !isInstalled && p != PwaPlatform.desktop;
        return Row(
          children: [
            Expanded(
              child: _ChoiceTile(
                key: const Key('start-reading'),
                icon: Icons.menu_book_outlined,
                label: 'Mulai baca',
                onTap: () => _finish(context),
              ),
            ),
            if (showInstall) ...[
              const SizedBox(width: AppTokens.space8),
              Expanded(
                child: _ChoiceTile(
                  key: Key(
                    p == PwaPlatform.ios
                        ? 'install-ios'
                        : 'install-android',
                  ),
                  icon: p == PwaPlatform.ios ? Icons.apple : Icons.android,
                  label: p == PwaPlatform.ios
                      ? 'Pasang di iPhone'
                      : 'Pasang aplikasi',
                  onTap: () => installOrGuide(context, p),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
```

Pada `_ChoiceTile`, ubah `Text(label, ...)` menjadi:

```dart
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AppText.meta11.copyWith(
                fontSize: AppTokens.fs12,
                fontWeight: FontWeight.w600,
                color: AppTokens.textOf(context),
              ),
            ),
```

- [ ] **Step 4: Jalankan test, pastikan lulus**

Run: `flutter test test/onboarding_test.dart`
Expected: PASS (semua test).

- [ ] **Step 5: Analyze**

Run: `dart analyze lib/features/onboarding/onboarding_screen.dart test/onboarding_test.dart`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add lib/features/onboarding/onboarding_screen.dart test/onboarding_test.dart
git commit -m "feat(onboarding): tombol install sesuai platform dan status"
```

---

### Task 4: Baris "Pasang aplikasi" di Setelan

**Files:**
- Modify: `lib/features/settings/settings_screen.dart`
- Modify: `test/settings_test.dart`

- [ ] **Step 1: Tulis test yang gagal**

Tambahkan import di `test/settings_test.dart`:

```dart
import 'package:alkitab_pwa/app/scope.dart';
import 'package:alkitab_pwa/core/services/pwa_install.dart';
import 'package:alkitab_pwa/features/settings/settings_screen.dart';
```

Tambah helper di bawah import (sebelum `void main()`):

```dart
Widget _settings(Harness h, {PwaPlatform? platform, bool? installed}) {
  final d = h.deps;
  return AppScope(
    bible: d.bible,
    highlights: d.highlights,
    settings: d.settings,
    downloads: d.downloads,
    sync: d.sync,
    audio: d.audio,
    video: d.video,
    storage: d.storage,
    audioService: d.audioService,
    child: MaterialApp(
      home: SettingsScreen(platform: platform, installed: installed),
    ),
  );
}
```

Tambah test di dalam `void main()`:

```dart
  testWidgets('setelan: baris pasang aplikasi sesuai platform/status', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(_settings(h, platform: PwaPlatform.android));
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsOneWidget);
    expect(find.text('Android'), findsOneWidget);

    await tester.pumpWidget(_settings(h, platform: PwaPlatform.ios));
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsOneWidget);
    expect(find.text('iPhone'), findsOneWidget);

    await tester.pumpWidget(
      _settings(h, platform: PwaPlatform.android, installed: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsNothing);

    await tester.pumpWidget(_settings(h, platform: PwaPlatform.desktop));
    await tester.pumpAndSettle();
    expect(find.text('Pasang aplikasi'), findsNothing);
  });
```

- [ ] **Step 2: Jalankan test, pastikan gagal**

Run: `flutter test test/settings_test.dart`
Expected: FAIL — `SettingsScreen` belum punya parameter `platform`/`installed`; teks `Pasang aplikasi` tidak ditemukan.

- [ ] **Step 3: Implementasi baris Setelan**

Di `lib/features/settings/settings_screen.dart`:

Tambah import:

```dart
import '../../core/services/pwa_install.dart';
import '../onboarding/install_action.dart';
```

Ganti konstruktor dan tambah field:

```dart
  const SettingsScreen({super.key, this.platform, this.installed});

  /// Override untuk test; `null` berarti baca deteksi global.
  final PwaPlatform? platform;
  final bool? installed;
```

Sisipkan `_installRow(context),` tepat setelah baris "Unduhan offline" di dalam `Column(children: [...])`.

Tambah method baru setelah `_row`:

```dart
  Widget _installRow(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: pwaInstalled,
      builder: (context, liveInstalled, _) {
        final p = platform ?? pwaPlatform;
        final isInstalled = installed ?? liveInstalled;
        if (isInstalled || p == PwaPlatform.desktop) {
          return const SizedBox.shrink();
        }
        return _row(
          context,
          label: 'Pasang aplikasi',
          value: p == PwaPlatform.ios ? 'iPhone' : 'Android',
          onTap: () => installOrGuide(context, p),
        );
      },
    );
  }
```

- [ ] **Step 4: Jalankan test, pastikan lulus**

Run: `flutter test test/settings_test.dart`
Expected: PASS (semua test).

- [ ] **Step 5: Analyze**

Run: `dart analyze lib/features/settings/settings_screen.dart test/settings_test.dart`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

```bash
git add lib/features/settings/settings_screen.dart test/settings_test.dart
git commit -m "feat(setelan): baris pasang aplikasi yang hilang setelah terpasang"
```

---

### Task 5: Verifikasi penuh

**Files:** tidak ada file baru.

- [ ] **Step 1: Format**

Run: `dart format lib/core/services/pwa_install_stub.dart lib/core/services/pwa_install_web.dart lib/features/onboarding/install_action.dart lib/features/onboarding/onboarding_screen.dart lib/features/settings/settings_screen.dart test/pwa_install_test.dart test/onboarding_test.dart test/settings_test.dart`
Expected: `Formatted ...` atau tidak ada perubahan.

- [ ] **Step 2: Analyze seluruh proyek**

Run: `dart analyze`
Expected: `No issues found!`

- [ ] **Step 3: Seluruh test**

Run: `flutter test`
Expected: EXIT 0, tidak ada penanda `[E]`.

- [ ] **Step 4: Commit sisa format bila ada**

```bash
git add -u
git commit -m "chore: format setelah perubahan install PWA"
```

Hanya jalankan bila `git status --short` menunjukkan perubahan.
