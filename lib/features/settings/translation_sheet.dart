import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/network/api_client.dart';
import '../../core/services/content_package.dart';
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
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).downloads.loadTranslations();
    });
  }

  Future<void> _pick(DownloadStore store, Manifest item) async {
    final scope = AppScope.of(context);
    final current =
        item.translationId == store.activeTranslation &&
        item.version == store.activeVersion;
    if (current) {
      await scope.settings.setTranslation(item.abbreviation);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    // Paket yang sudah pernah diunduh langsung dipakai tanpa unduh ulang.
    final installed = await scope.storage.readFile(
      packageKey(item.version, translation: item.translationId),
    );
    if (installed == null) {
      final ok = await store.downloadTranslation(item);
      if (!ok || !mounted) return;
    }

    final switched = await scope.switcher.switchTo(item);
    if (switched) {
      store.setActiveLocal(item.translationId, item.version);
      await scope.audio.refreshAvailability(item.translationId);
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          switched
              ? '${item.abbreviation} aktif.'
              : '${item.abbreviation} tidak bisa dibuka. Coba lagi.',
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
        final q = _query.trim().toLowerCase();
        final items = q.isEmpty
            ? store.translations.toList()
            : store.translations.where((t) {
                final haystack =
                    '${t.translationName} ${t.abbreviation} '
                            '${t.translationId} ${t.language}'
                        .toLowerCase();
                return haystack.contains(q);
              }).toList();
        // Terjemahan yang sudah terunduh (dan aktif) tampil paling atas.
        final installed = installedTranslations(store.prefs);
        final order = {
          for (var i = 0; i < items.length; i++) items[i].translationId: i,
        };
        items.sort((a, b) {
          final da = installed.containsKey(a.translationId) ? 0 : 1;
          final db = installed.containsKey(b.translationId) ? 0 : 1;
          if (da != db) return da - db;
          final aa = a.translationId == store.activeTranslation ? 0 : 1;
          final ab = b.translationId == store.activeTranslation ? 0 : 1;
          if (aa != ab) return aa - ab;
          return order[a.translationId]!.compareTo(order[b.translationId]!);
        });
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
            TextField(
              key: const Key('translation-search'),
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              style: AppText.body13,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Cari terjemahan…',
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space8),
                      child: _row(context, store, item),
                    ),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppTokens.space16,
                      ),
                      child: Text(
                        'Tidak ada terjemahan yang cocok.',
                        textAlign: TextAlign.center,
                        style: AppText.meta11,
                      ),
                    ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    'Terjemahan yang sudah diunduh tersimpan di perangkat dan '
                    'bisa dipindah tanpa mengunduh ulang. Catatan Anda tetap '
                    'tersimpan.',
                    style: AppText.meta11.copyWith(height: 1.4),
                  ),
                ],
              ),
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
    final installed =
        installedTranslations(store.prefs)[item.translationId] == item.version;
    final hasAudio = item.audio?.hasTimings ?? false;
    final base = current
        ? 'Dipakai · versi ${item.version}'
        : installed
        ? 'Terunduh · versi ${item.version}'
        : active
        ? 'Versi ${item.version} tersedia · $size'
        : 'Unduh · $size';
    final status = hasAudio ? '$base · Audio tersedia' : base;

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
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.translationName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body13.copyWith(
                            color: AppTokens.textOf(context),
                          ),
                        ),
                      ),
                      if (hasAudio) ...[
                        const SizedBox(width: AppTokens.space4),
                        const Icon(
                          Icons.headphones_outlined,
                          size: 14,
                          color: AppTokens.primary,
                          semanticLabel: 'Audio tersedia',
                        ),
                      ],
                    ],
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
                  installed ? 'Pakai' : (active ? 'Perbarui' : 'Unduh'),
                  style: AppText.buttonSm.copyWith(color: AppTokens.primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
