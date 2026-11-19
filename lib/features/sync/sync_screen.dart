import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/kit.dart';

/// Layar Sinkron: cek manifest, unduh paket, verifikasi, log hasil.
class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key});

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppScope.of(context).sync.check();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).sync;
    return Scaffold(
      appBar: const AppTopBar(title: 'Sinkron Konten', showBack: true),
      body: Observer(
        builder: (_) => Padding(
          padding: const EdgeInsets.all(AppTokens.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SurfaceCard(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const IconBadge(icon: Icons.sync),
                        const SizedBox(width: AppTokens.space12),
                        Expanded(
                          child: Text(
                            store.isSyncing ? 'Memeriksa…' : 'Status konten',
                            style: AppText.pericope.copyWith(
                              fontSize: AppTokens.fs15,
                            ),
                          ),
                        ),
                        if (store.isSyncing)
                          Text(
                            '${(store.progress * 100).round()}%',
                            style: AppText.meta11.copyWith(
                              color: AppTokens.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                    if (store.isSyncing) ...[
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
                    const SizedBox(height: AppTokens.space12),
                    Text(
                      store.message ?? 'Memeriksa versi konten…',
                      style: AppText.body13.copyWith(
                        height: 1.5,
                        color: AppTokens.textOf(context),
                      ),
                    ),
                    const SizedBox(height: AppTokens.space16),
                    AppButton(
                      label: 'Periksa lagi',
                      icon: Icons.refresh,
                      soft: true,
                      onPressed: store.isSyncing ? null : store.check,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                'Sinkron tidak pernah menyentuh catatan, bookmark, atau '
                'sorotan.',
                style: AppText.meta11.copyWith(color: AppTokens.textFaint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
