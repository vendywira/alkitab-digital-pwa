import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/sheet.dart';
import '../notes/manage_tags_sheet.dart';
import 'translation_sheet.dart';

/// Layar Setelan: terjemahan, unduhan, tentang, mode gelap, tag, ukuran teks.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: const AppTopBar(title: 'Setelan'),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.space8),
        children: [
          _section('Alkitab'),
          _row(
            context,
            icon: Icons.translate,
            label: 'Terjemahan default',
            value: scope.settings.translation,
            onTap: () => showTranslationSheet(context),
          ),
          _row(
            context,
            icon: Icons.download_outlined,
            label: 'Unduhan offline',
            value: '12 MB · TB',
            onTap: () => context.push('/unduhan'),
          ),
          _row(
            context,
            icon: Icons.sync,
            label: 'Sinkron konten',
            value: 'Otomatis',
            onTap: () => context.push('/sinkron'),
          ),
          _row(
            context,
            icon: Icons.bookmark_border,
            label: 'Bookmark saya',
            value: '',
            onTap: () => context.push('/bookmark'),
          ),
          _row(
            context,
            icon: Icons.brush_outlined,
            label: 'Sorotan saya',
            value: '',
            onTap: () => context.push('/sorotan'),
          ),
          _row(
            context,
            icon: Icons.info_outline,
            label: 'Tentang Alkitab',
            value: 'v1.0.0',
            onTap: () => showAboutSheet(context),
          ),
          _section('Tampilan'),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space16,
            ),
            value: scope.settings.darkMode,
            onChanged: scope.settings.setDarkMode,
            title: Text('Mode gelap', style: AppText.body),
            secondary: const Icon(Icons.dark_mode_outlined, size: 20),
            activeThumbColor: AppTokens.primary,
          ),
          ListTile(
            leading: const Icon(Icons.text_fields, size: 20),
            title: Text('Ukuran teks', style: AppText.body),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: AppTokens.space8),
              child: SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 1.0, label: Text('100')),
                  ButtonSegment(value: 1.25, label: Text('125')),
                  ButtonSegment(value: 1.5, label: Text('150')),
                ],
                selected: {scope.settings.textScale},
                showSelectedIcon: false,
                onSelectionChanged: (v) => scope.settings.setTextScale(v.first),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.sell_outlined, size: 20),
            title: Text('Kelola tag', style: AppText.body),
            trailing: const Icon(Icons.chevron_right, size: 18),
            onTap: () => showManageTagsSheet(context),
          ),
          const SizedBox(height: AppTokens.space24),
          Center(
            child: Text(
              'Tersimpan offline · tanpa akun',
              style: AppText.meta.copyWith(color: AppTokens.textFaint),
            ),
          ),
          const SizedBox(height: AppTokens.space24),
        ],
      ),
    );
  }

  Widget _section(String label) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space16,
          AppTokens.space16,
          AppTokens.space6,
        ),
        child: Text(
          label.toUpperCase(),
          style: AppText.meta.copyWith(
            fontSize: 10,
            letterSpacing: 0.8,
            fontWeight: FontWeight.w600,
            color: AppTokens.textFaint,
          ),
        ),
      );

  Widget _row(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, size: 20),
      title: Text(label, style: AppText.body),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: AppText.meta),
          const SizedBox(width: AppTokens.space4),
          const Icon(Icons.chevron_right, size: 18),
        ],
      ),
      onTap: onTap,
    );
  }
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
            style: AppText.body.copyWith(height: 1.5),
          ),
          const SizedBox(height: AppTokens.space12),
          Text('Versi 1.0.0 · Terjemahan Baru (TB)', style: AppText.meta),
        ],
      ),
    );
