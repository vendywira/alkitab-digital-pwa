import 'package:alkitab_pwa/app/loading_view.dart';
import 'package:alkitab_pwa/features/onboarding/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
    // Tombol mulai belum boleh dipakai sebelum paket siap.
    expect(find.text('Mulai Membaca'), findsNothing);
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
    expect(find.text('Mulai Membaca'), findsNothing);
  });

  testWidgets('setelah paket siap tombol mulai muncul', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));

    expect(find.text('Mulai Membaca'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('layar muat pengguna lama menampilkan ayat dan progres', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: BootLoadingView(
          progress: 0.3,
          message: 'Membuka paket Alkitab…',
        ),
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
}
