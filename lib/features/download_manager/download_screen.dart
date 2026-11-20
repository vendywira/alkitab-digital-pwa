import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/kit.dart';

/// Layar Unduhan offline: status manifest, ukuran, tombol unduh.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppScope.of(context).downloads.loadManifest();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).downloads;
    return Scaffold(
      appBar: const AppTopBar(title: 'Unduhan Offline', showBack: true),
      body: Observer(
        builder: (_) => ListView(
          padding: const EdgeInsets.all(AppTokens.space16),
          children: [
            SurfaceCard(
              padding: const EdgeInsets.all(AppTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const IconBadge(icon: Icons.menu_book_outlined),
                      const SizedBox(width: AppTokens.space12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${store.manifest?.translationName ?? 'Terjemahan Baru'} '
                              '(${store.manifest?.abbreviation ?? 'TB'})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.pericope.copyWith(
                                fontSize: AppTokens.fs15,
                              ),
                            ),
                            const SizedBox(height: AppTokens.space2),
                            Text(
                              store.manifest == null
                                  ? 'Tersimpan offline · 12 MB · TB'
                                  : 'Versi ${store.manifest!.version} · '
                                        '${(store.manifest!.zipSize / 1024 / 1024).toStringAsFixed(1)} MB',
                              style: AppText.meta11,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (store.isLoading) ...[
                    const SizedBox(height: AppTokens.space12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: store.progress == 0 ? null : store.progress,
                        minHeight: 6,
                        backgroundColor: AppTokens.primarySoft,
                      ),
                    ),
                  ],
                  if (store.error != null) ...[
                    const SizedBox(height: AppTokens.space8),
                    Text(
                      store.error!,
                      style: AppText.meta11.copyWith(color: AppTokens.danger),
                    ),
                  ],
                  const SizedBox(height: AppTokens.space12),
                  AppButton(
                    label: store.done ? 'Terverifikasi' : 'Unduh konten',
                    icon: Icons.download_outlined,
                    onPressed: store.isLoading ? null : store.download,
                  ),
                  const SizedBox(height: AppTokens.space8),
                  AppButton(
                    label: 'Periksa manifest',
                    soft: true,
                    onPressed: store.loadManifest,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            Container(
              padding: const EdgeInsets.all(AppTokens.space12),
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Text(
                'Unduhan baru dipakai setelah checksum cocok. Versi lama '
                'tetap terbuka bila unduhan gagal.',
                style: AppText.meta11.copyWith(
                  height: 1.5,
                  color: AppTokens.primary,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            Text(
              'Sinkron otomatis memeriksa versi baru saat aplikasi dibuka.',
              style: AppText.meta11,
            ),
          ],
        ),
      ),
    );
  }
}
