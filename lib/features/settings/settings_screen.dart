import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/sheet.dart';
import '../notes/manage_tags_sheet.dart';
import 'translation_sheet.dart';

/// Layar Setelan (mockup 16): satu kartu 6–7 baris + catatan bawah.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: const AppTopBar(title: 'Setelan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space16,
          AppTokens.space16,
          0,
        ),
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppTokens.surfaceOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: AppTokens.borderOf(context)),
            ),
            child: Column(
              children: [
                _row(
                  context,
                  label: 'Terjemahan default',
                  value: scope.settings.translation,
                  onTap: () => showTranslationSheet(context),
                ),
                _row(
                  context,
                  label: 'Unduhan offline',
                  value: '${scope.settings.translation} · tersimpan',
                  onTap: () => context.push('/unduhan'),
                ),
                _row(
                  context,
                  label: 'Sinkron konten',
                  value: 'Otomatis',
                  onTap: () => context.push('/sinkron'),
                ),
                _row(
                  context,
                  label: 'Tentang Alkitab',
                  value: 'Versi 1.0',
                  onTap: () => showAboutSheet(context),
                ),
                _darkRow(
                  context,
                  scope.settings.darkMode,
                  scope.settings.setDarkMode,
                ),
                _row(
                  context,
                  label: 'Kelola tag',
                  value: '',
                  onTap: () => showManageTagsSheet(context),
                ),
                _sizeRow(context),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space12),
          Text('Tersimpan offline · tanpa akun', style: AppText.meta11),
          const SizedBox(height: AppTokens.space24),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppTokens.borderOf(context)),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppText.body13.copyWith(
                  color: AppTokens.textOf(context),
                ),
              ),
            ),
            if (value.isNotEmpty)
              Text(
                value,
                style: AppText.meta11.copyWith(
                  fontSize: AppTokens.fs12,
                  color: AppTokens.textSoft,
                ),
              ),
            const SizedBox(width: AppTokens.space6),
            Text(
              '›',
              style: TextStyle(
                fontFamily: AppTokens.fontFamily,
                fontSize: AppTokens.fs14,
                color: AppTokens.textSoft,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _darkRow(BuildContext context, bool value, ValueChanged<bool> onSet) {
    return GestureDetector(
      key: const Key('dark-toggle'),
      onTap: () => onSet(!value),
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 55,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppTokens.borderOf(context)),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Mode gelap',
                style: AppText.body13.copyWith(
                  fontSize: AppTokens.fs12,
                  color: AppTokens.textOf(context),
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 40,
              height: 24,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? AppTokens.primary : AppTokens.border,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Align(
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sizeRow(BuildContext context) {
    final scope = AppScope.of(context);
    return Container(
      height: 55,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Ukuran teks',
              style: AppText.body13.copyWith(color: AppTokens.textOf(context)),
            ),
          ),
          for (final (i, scale) in SettingsScales.values.indexed) ...[
            if (i > 0) const SizedBox(width: AppTokens.space4),
            GestureDetector(
              onTap: () => scope.settings.setTextScale(scale),
              child: Container(
                height: 27,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space10,
                  vertical: AppTokens.space6,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scope.settings.textScale == scale
                      ? AppTokens.primary
                      : (AppTokens.isDark(context)
                            ? AppTokens.darkSurface
                            : AppTokens.bg),
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(
                    color: scope.settings.textScale == scale
                        ? AppTokens.primary
                        : AppTokens.borderOf(context),
                  ),
                ),
                child: Text(
                  '${(scale * 100).round()}',
                  style: AppText.meta11.copyWith(
                    color: scope.settings.textScale == scale
                        ? Colors.white
                        : AppTokens.textSoft,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

abstract final class SettingsScales {
  static const values = [1.0, 1.25, 1.5];
}

Future<void> showAboutSheet(BuildContext context) => showAppSheet<void>(
  context,
  title: 'Tentang Alkitab',
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Alkitab berjalan sepenuhnya offline. Konten disimpan di perangkat, '
        'tanpa akun dan tanpa pelacakan.',
        style: AppText.body13.copyWith(
          height: 1.5,
          color: AppTokens.textOf(context),
        ),
      ),
      const SizedBox(height: AppTokens.space12),
      Text('Versi 1.0.0 · Terjemahan Baru (TB)', style: AppText.meta11),
    ],
  ),
);
