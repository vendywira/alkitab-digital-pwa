import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/loading_view.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/pwa_install.dart';
import 'install_action.dart';

/// Layar sambutan pertama (mockup 1). Teks persis mockup.
///
/// Saat [loading] (instalasi pertama mengunduh paket Alkitab) layar ini juga
/// menampilkan progres unduhan; tombol mulai baru aktif setelah selesai.
class OnboardingScreen extends StatelessWidget {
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

  final bool loading;
  final double? progress;
  final String? message;
  final String? error;
  final VoidCallback? onRetry;

  /// Override untuk test; `null` berarti baca deteksi global.
  final PwaPlatform? platform;
  final bool? installed;

  static const points = [
    (
      icon: Icons.menu_book_outlined,
      text: 'Baca per pasal dan ayat, tanpa bingung',
    ),
    (icon: Icons.pinch, text: 'Cubit layar untuk mengubah ukuran huruf'),
    (
      icon: Icons.touch_app_outlined,
      text: 'Ketuk ayat untuk highlight, catatan, dan bagikan',
    ),
    (
      icon: Icons.headphones_outlined,
      text: 'Tersedia audio pembaca alkitab',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final blocked = loading || error != null;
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
            Text('Selamat datang di Alkitab Digital', style: AppText.title28),
            const SizedBox(height: AppTokens.space16),
            Text(
              'Baca firman dengan tenang. Huruf bisa dibesarkan, '
              'ayat bisa ditandai.',
              style: AppText.onboardingSub,
            ),
            if (loading) ...[
              const SizedBox(height: AppTokens.space16),
              _setupCard(context),
            ],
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
      // Tombol aksi selalu terlihat walau daftar fitur perlu digulir.
      bottomNavigationBar: blocked
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space24,
                  0,
                  AppTokens.space24,
                  AppTokens.space16,
                ),
                child: _choices(context),
              ),
            ),
    );
  }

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
                    p == PwaPlatform.ios ? 'install-ios' : 'install-android',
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

  Future<void> _finish(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
    if (context.mounted) context.go('/baca');
  }

  /// Kartu progres: unduhan paket Alkitab + status/kesalahan.
  Widget _setupCard(BuildContext context) {
    final value = progress;
    final percent = value != null && value > 0 && value < 1
        ? '${(value * 100).round()}%'
        : null;
    return Container(
      padding: const EdgeInsets.all(AppTokens.space16),
      decoration: BoxDecoration(
        color: AppTokens.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                error == null
                    ? Icons.cloud_download_outlined
                    : Icons.error_outline,
                size: 18,
                color: error == null ? AppTokens.primary : AppTokens.danger,
              ),
              const SizedBox(width: AppTokens.space8),
              Expanded(
                child: Text(
                  error ?? message ?? 'Sedang memuat Alkitab…',
                  style: AppText.body13.copyWith(
                    fontSize: AppTokens.fs13,
                    color: error == null
                        ? AppTokens.textOf(context)
                        : AppTokens.danger,
                  ),
                ),
              ),
              if (error == null && percent != null)
                Text(percent, style: AppText.meta11),
            ],
          ),
          const SizedBox(height: AppTokens.space12),
          if (error == null)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              child: LinearProgressIndicator(
                value: value != null && value > 0 && value < 1 ? value : null,
                minHeight: 8,
                backgroundColor: AppTokens.primarySoft,
                color: AppTokens.primary,
              ),
            )
          else
            SizedBox(
              height: 44,
              child: FilledButton.tonal(
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
            ),
          const SizedBox(height: AppTokens.space16),
          RotatingVerse(
            compact: true,
            fontSize: AppTokens.fs13,
            textColor: AppTokens.textAlt,
            referenceColor: AppTokens.primary,
          ),
        ],
      ),
    );
  }
}

/// Kartu platform: ikon bulat + label pendek.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppTokens.isDark(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 88,
        decoration: BoxDecoration(
          color: AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: AppTokens.borderOf(context)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: dark ? AppTokens.darkSelected : AppTokens.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 21,
                color: dark ? AppTokens.accent : AppTokens.primary,
              ),
            ),
            const SizedBox(height: AppTokens.space8),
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
          ],
        ),
      ),
    );
  }
}
