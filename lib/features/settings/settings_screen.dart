import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/audio_chapter_service.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/content_package.dart';
import '../../core/services/pwa_install.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/sheet.dart';
import '../notes/manage_tags_sheet.dart';
import '../onboarding/install_action.dart';
import 'translation_sheet.dart';

/// Layar Setelan (mockup 16): satu kartu 6–7 baris + catatan bawah.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.platform, this.installed});

  /// Override untuk test; `null` berarti baca deteksi global.
  final PwaPlatform? platform;
  final bool? installed;

  static String _offlineSummary(AppScope scope) {
    final prefs = scope.downloads.prefs;
    final translations = installedTranslations(prefs).length;
    final audio = audioDownloads(prefs).length;
    final base = '$translations terjemahan';
    return audio > 0 ? '$base · $audio audio' : base;
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: const AppTopBar(title: 'Setelan'),
      body: Observer(
        builder: (_) => ListView(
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
                    value: _offlineSummary(scope),
                    onTap: () => context.push('/unduhan'),
                  ),
                  _installRow(context),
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
                  _row(
                    context,
                    label: 'Cadangkan catatan',
                    value: 'JSON',
                    onTap: () => backupData(context),
                  ),
                  _row(
                    context,
                    label: 'Pulihkan cadangan',
                    value: '',
                    onTap: () => restoreData(context),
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
    final settings = scope.settings;
    final scale = settings.textScale;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space14,
        AppTokens.space10,
        AppTokens.space10,
        AppTokens.space12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ukuran teks',
                  style: AppText.body13.copyWith(
                    color: AppTokens.textOf(context),
                  ),
                ),
                const SizedBox(height: AppTokens.space6),
                Text(
                  'Contoh teks ayat',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body13.copyWith(
                    // Pratinjau ikut membesar, dibatasi agar tidak meluber.
                    fontSize: AppTokens.fs13 * (scale > 1.4 ? 1.4 : scale),
                    color: AppTokens.textSoft,
                  ),
                ),
              ],
            ),
          ),
          _sizeButton(
            context,
            key: const Key('text-smaller'),
            icon: Icons.text_decrease,
            // Batas sama dengan SettingsStore.textScale (0.8–2.0).
            enabled: scale > 0.81,
            onTap: () => settings.setTextScale(scale - 0.05),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '${settings.zoomPercent}%',
              key: const Key('text-scale-value'),
              textAlign: TextAlign.center,
              style: AppText.meta11.copyWith(
                fontSize: AppTokens.fs12,
                fontWeight: FontWeight.w600,
                color: AppTokens.textOf(context),
              ),
            ),
          ),
          _sizeButton(
            context,
            key: const Key('text-larger'),
            icon: Icons.text_increase,
            enabled: scale < 1.99,
            onTap: () => settings.setTextScale(scale + 0.05),
          ),
        ],
      ),
    );
  }

  Widget _sizeButton(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTokens.isDark(context)
              ? AppTokens.darkSurface
              : AppTokens.bg,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: Border.all(color: AppTokens.borderOf(context)),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? AppTokens.primary : AppTokens.textFaint,
        ),
      ),
    );
  }
}

/// Cadangkan catatan/sorotan/bookmark/tag ke berkas JSON. Di web langsung
/// terunduh; di mobile lewat dialog simpan bawaan `file_picker`.
Future<void> backupData(BuildContext context) async {
  final scope = AppScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final json = await BackupService(scope.highlights.db).exportJson();
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await FilePicker.platform.saveFile(
      dialogTitle: 'Simpan cadangan',
      fileName: 'alkitab-catatan-$day.json',
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: utf8.encode(json),
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          saved == null ? 'Cadangan dibatalkan.' : 'Cadangan tersimpan.',
        ),
      ),
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Gagal mencadangkan: $e')));
  }
}

/// Gabungkan berkas cadangan ke data saat ini. Baris dengan ID sama ditimpa.
Future<void> restoreData(BuildContext context) async {
  final scope = AppScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final picked = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
    withData: true,
  );
  final bytes = picked?.files.single.bytes;
  if (bytes == null) return;
  if (!context.mounted) return;

  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Pulihkan cadangan?'),
      content: const Text(
        'Catatan, sorotan, bookmark, dan tag dari berkas akan digabungkan. '
        'Data dengan ID yang sama ditimpa.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Pulihkan'),
        ),
      ],
    ),
  );
  if (ok != true) return;

  try {
    final counts = await BackupService(
      scope.highlights.db,
    ).importJson(utf8.decode(bytes));
    await scope.highlights.load();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Dipulihkan: ${counts['notes']} catatan, '
          '${counts['highlights']} sorotan, '
          '${counts['bookmarks']} bookmark.',
        ),
      ),
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Gagal memulihkan: $e')));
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
        style: AppText.body13.copyWith(
          height: 1.5,
          color: AppTokens.textOf(context),
        ),
      ),
      const SizedBox(height: AppTokens.space12),
      FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (context, snap) {
          final version = snap.data?.version ?? '2.0.0';
          return Text(
            'Versi $version · Terjemahan Baru (TB)',
            style: AppText.meta11,
          );
        },
      ),
    ],
  ),
);
