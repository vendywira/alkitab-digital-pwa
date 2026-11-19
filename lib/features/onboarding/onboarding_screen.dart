import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/tokens.dart';

/// Layar sambutan pertama (mockup 1). Teks persis mockup.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  static const points = [
    (
      icon: Icons.menu_book_outlined,
      text: 'Baca per pasal dan ayat, tanpa bingung',
    ),
    (
      icon: Icons.text_fields,
      text: 'Cubit layar untuk mengubah ukuran huruf',
    ),
    (
      icon: Icons.touch_app_outlined,
      text: 'Ketuk ayat untuk highlight, catatan, dan bagikan',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppTokens.space24),
          children: [
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Center(
                child: Icon(
                  Icons.auto_stories_outlined,
                  size: 72,
                  color: AppTokens.primary,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space16),
            Text('Selamat datang di Alkitab', style: AppText.title28),
            const SizedBox(height: AppTokens.space16),
            Text(
              'Baca firman dengan tenang. Huruf bisa dibesarkan, '
              'ayat bisa ditandai.',
              style: AppText.onboardingSub,
            ),
            const SizedBox(height: AppTokens.space16),
            for (final p in points) ...[
              Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space16,
                  vertical: AppTokens.space12,
                ),
                decoration: BoxDecoration(
                  color: AppTokens.surface,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: AppTokens.border),
                ),
                child: Row(
                  children: [
                    Icon(p.icon, size: 18, color: AppTokens.primary),
                    const SizedBox(width: AppTokens.space12),
                    Expanded(
                      child: Text(
                        p.text,
                        style: AppText.body14.copyWith(
                          height: 1.25,
                          color: AppTokens.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space8),
            ],
            const SizedBox(height: AppTokens.space8),
            SizedBox(
              height: 52,
              child: TextButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('onboarding_done', true);
                  if (context.mounted) context.go('/baca');
                },
                style: TextButton.styleFrom(
                  backgroundColor: AppTokens.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  ),
                  textStyle: AppText.button.copyWith(fontSize: AppTokens.fs16),
                ),
                child: const Text('Mulai Membaca'),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            Text(
              'Tanpa daftar akun. Langsung baca.',
              textAlign: TextAlign.center,
              style: AppText.meta11.copyWith(
                fontSize: AppTokens.fs12,
                color: AppTokens.textFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
