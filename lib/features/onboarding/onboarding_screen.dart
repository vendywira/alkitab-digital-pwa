import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/tokens.dart';

/// Layar sambutan pertama. Teks persis mockup.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  static const points = [
    (icon: Icons.offline_bolt_outlined, text: 'Baca tanpa koneksi, kapan saja'),
    (icon: Icons.edit_note, text: 'Catat renungan dan sorot ayat'),
    (icon: Icons.lock_outline, text: 'Tanpa akun, data di perangkat Anda'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTokens.primary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(AppTokens.space16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                ),
                child: const Icon(
                  Icons.menu_book,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(height: AppTokens.space24),
              Text(
                'Selamat datang di Alkitab',
                style: AppText.verse.copyWith(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppTokens.space8),
              Text(
                'Baca, renungkan, dan simpan dalam satu aplikasi.',
                style: AppText.body.copyWith(
                  color: Colors.white.withValues(alpha: 0.75),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppTokens.space24),
              for (final p in points) ...[
                Row(
                  children: [
                    Icon(p.icon, size: 18, color: AppTokens.accent),
                    const SizedBox(width: AppTokens.space12),
                    Expanded(
                      child: Text(
                        p.text,
                        style: AppText.body.copyWith(color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space12),
              ],
              const Spacer(),
              FilledButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('onboarding_done', true);
                  if (context.mounted) context.go('/baca');
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppTokens.accent,
                  foregroundColor: AppTokens.text,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Mulai Membaca'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
