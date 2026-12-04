import 'package:alkitab_pwa/app/loading_view.dart';
import 'package:alkitab_pwa/core/services/pwa_install.dart';
import 'package:alkitab_pwa/features/onboarding/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _choice(String key) => find.byKey(Key(key));

void main() {
  testWidgets('instalasi pertama menampilkan progres unduhan Alkitab', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OnboardingScreen(
          loading: true,
          progress: 0.42,
          message: 'Sedang mengunduh Alkitab TB dari server…',
        ),
      ),
    );

    expect(
      find.text('Sedang mengunduh Alkitab TB dari server…'),
      findsOneWidget,
    );
    expect(find.text('42%'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.42);
    // Pilihan belum boleh dipakai sebelum paket siap.
    expect(_choice('start-reading'), findsNothing);
  });

  testWidgets('progres tanpa nilai pasti tampil sebagai bar berjalan', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OnboardingScreen(
          loading: true,
          message: 'Sedang memuat Alkitab…',
        ),
      ),
    );

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, isNull);
    expect(find.text('Sedang memuat Alkitab…'), findsOneWidget);
  });

  testWidgets('gagal unduh menampilkan pesan dan tombol coba lagi', (
    tester,
  ) async {
    var retried = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          loading: true,
          error: 'Unduhan gagal.',
          onRetry: () => retried++,
        ),
      ),
    );

    expect(find.text('Unduhan gagal.'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    expect(retried, 1);
    expect(_choice('start-reading'), findsNothing);
  });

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
        MaterialApp(home: OnboardingScreen(platform: p, installed: true)),
      );

      expect(_choice('start-reading'), findsOneWidget);
      expect(_choice('install-android'), findsNothing, reason: '$p');
      expect(_choice('install-ios'), findsNothing, reason: '$p');
    }
  });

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

  testWidgets('layar muat pengguna lama menampilkan ayat dan progres', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: BootLoadingView(progress: 0.3, message: 'Membuka paket Alkitab…'),
      ),
    );

    expect(find.text('Alkitab Digital'), findsOneWidget);
    expect(find.text('Membuka paket Alkitab…'), findsOneWidget);
    expect(find.byType(RotatingVerse), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.3);
  });

  test('menampilkan keterangan audio', () {
    expect(
      OnboardingScreen.points.any(
        (p) => p.text.toLowerCase().contains('audio'),
      ),
      isTrue,
    );
  });
}
