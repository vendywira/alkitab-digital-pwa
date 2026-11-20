import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/network/api_client.dart';
import '../../core/services/app_reload.dart';
import '../../shared/widgets/sheet.dart';
import '../download_manager/download_store.dart';

/// Sheet Terjemahan: daftar diambil dari server (`/api/translations`),
/// lalu bisa diunduh dan langsung dipakai.
Future<void> showTranslationSheet(BuildContext context) {
  return showAppSheet<void>(
    context,
    title: 'Terjemahan',
    child: const _TranslationBody(),
  );
}

class _TranslationBody extends StatefulWidget {
  const _TranslationBody();

  @override
  State<_TranslationBody> createState() => _TranslationBodyState();
}

class _TranslationBodyState extends State<_TranslationBody> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).downloads.loadTranslations();
    });
  }

  Future<void> _pick(DownloadStore store, Manifest item) async {
    final current =
        item.translationId == store.activeTranslation &&
        item.version == store.activeVersion;
    if (current) {
      await AppScope.of(context).settings.setTranslation(item.abbreviation);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final ok = await store.downloadTranslation(item);
    if (!ok || !mounted) return;
    await AppScope.of(context).settings.setTranslation(item.abbreviation);
    if (!mounted) return;
    // Paket aktif baru terbaca setelah aplikasi dimuat ulang.
    if (reloadApp()) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${item.abbreviation} siap dipakai. Buka ulang aplikasi untuk memuatnya.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).downloads;
    return Observer(
      builder: (_) {
        if (store.isLoading && store.translations.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.space24),
            child: Column(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: AppTokens.space12),
                Text('Mengambil daftar terjemahan…', style: AppText.meta11),
              ],
            ),
          );
        }
        if (store.error != null && store.translations.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                store.error!,
                style: AppText.meta11.copyWith(color: AppTokens.danger),
              ),
              const SizedBox(height: AppTokens.space8),
              SheetAction(
                icon: Icons.refresh,
                label: 'Coba lagi',
                onTap: store.loadTranslations,
              ),
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (store.downloadingId != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: LinearProgressIndicator(
                  value: store.progress > 0 && store.progress < 1
                      ? store.progress
                      : null,
                  minHeight: 6,
                  backgroundColor: AppTokens.primarySoft,
                  color: AppTokens.primary,
                ),
              ),
              const SizedBox(height: AppTokens.space8),
            ],
            if (store.error != null && store.translations.isNotEmpty) ...[
              Text(
                store.error!,
                style: AppText.meta11.copyWith(color: AppTokens.danger),
              ),
              const SizedBox(height: AppTokens.space8),
            ],
            for (final item in store.translations)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space8),
                child: _row(context, store, item),
              ),
            const SizedBox(height: AppTokens.space4),
            Text(
              'Daftar dari server. Mengunduh terjemahan lain akan mengganti '
              'terjemahan aktif dan memuat ulang aplikasi; catatan Anda tetap '
              'tersimpan.',
              style: AppText.meta11.copyWith(height: 1.4),
            ),
          ],
        );
      },
    );
  }

  Widget _row(BuildContext context, DownloadStore store, Manifest item) {
    final active = item.translationId == store.activeTranslation;
    final current = active && item.version == store.activeVersion;
    final downloading = store.downloadingId == item.translationId;
    final size = item.zipSize > 0
        ? '${(item.zipSize / 1024 / 1024).toStringAsFixed(1)} MB'
        : 'ukuran tidak diketahui';
    final status = current
        ? 'Dipakai · versi ${item.version}'
        : active
        ? 'Versi ${item.version} tersedia · $size'
        : 'Unduh · $size';

    return GestureDetector(
      key: Key('translation-${item.translationId}'),
      behavior: HitTestBehavior.opaque,
      onTap: store.downloadingId != null ? null : () => _pick(store, item),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
        constraints: const BoxConstraints(minHeight: 62),
        decoration: BoxDecoration(
          color: AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(
            color: active ? AppTokens.primary : AppTokens.borderOf(context),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppTokens.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Text(
                item.abbreviation,
                style: AppText.buttonSm.copyWith(
                  fontSize: AppTokens.fs10,
                  color: AppTokens.primary,
                ),
              ),
            ),
            const SizedBox(width: AppTokens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.translationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body13.copyWith(
                      color: AppTokens.textOf(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space2),
                  Text(
                    status,
                    style: AppText.meta11.copyWith(
                      color: current ? AppTokens.success : AppTokens.textSoft,
                    ),
                  ),
                ],
              ),
            ),
            if (current)
              const Icon(Icons.check_circle, size: 20, color: AppTokens.primary)
            else if (downloading)
              Text(
                store.progress > 0 ? '${(store.progress * 100).round()}%' : '…',
                style: AppText.meta11.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppTokens.primary,
                ),
              )
            else
              Container(
                height: 27,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space10,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTokens.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                ),
                child: Text(
                  active ? 'Perbarui' : 'Unduh',
                  style: AppText.buttonSm.copyWith(color: AppTokens.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
