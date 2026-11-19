import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';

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
            Container(
              padding: const EdgeInsets.all(AppTokens.space16),
              decoration: BoxDecoration(
                color: AppTokens.surface,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: AppTokens.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Terjemahan Baru (TB)', style: AppText.pericope.copyWith(fontSize: 15)),
                  const SizedBox(height: AppTokens.space6),
                  Text(
                    store.manifest == null
                        ? 'Tersimpan offline · 12 MB · TB'
                        : 'Versi ${store.manifest!.version} · '
                            '${(store.manifest!.zipSize / 1024 / 1024).toStringAsFixed(1)} MB',
                    style: AppText.meta,
                  ),
                  if (store.isLoading) ...[
                    const SizedBox(height: AppTokens.space12),
                    LinearProgressIndicator(
                      value: store.progress == 0 ? null : store.progress,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ],
                  if (store.error != null) ...[
                    const SizedBox(height: AppTokens.space8),
                    Text(
                      store.error!,
                      style: AppText.meta.copyWith(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: AppTokens.space12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: store.isLoading ? null : store.download,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTokens.primary,
                            minimumSize: const Size.fromHeight(44),
                          ),
                          icon: const Icon(Icons.download, size: 18),
                          label: Text(store.done ? 'Terverifikasi' : 'Unduh konten'),
                        ),
                      ),
                      const SizedBox(width: AppTokens.space8),
                      OutlinedButton(
                        onPressed: store.loadManifest,
                        child: const Text('Cek'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space16),
            Text(
              'Konten disimpan di perangkat. Unduhan baru dipakai setelah '
              'checksum cocok, dan versi lama tetap terbuka bila gagal.',
              style: AppText.meta.copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
