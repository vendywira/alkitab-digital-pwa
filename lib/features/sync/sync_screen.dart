import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';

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
              if (store.isSyncing)
                LinearProgressIndicator(
                  value: store.progress == 0 ? null : store.progress,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              const SizedBox(height: AppTokens.space16),
              Text(
                store.message ?? 'Memeriksa versi konten…',
                style: AppText.body.copyWith(height: 1.5),
              ),
              const SizedBox(height: AppTokens.space24),
              OutlinedButton.icon(
                onPressed: store.isSyncing ? null : store.check,
                icon: const Icon(Icons.sync, size: 18),
                label: const Text('Periksa lagi'),
              ),
              const Spacer(),
              Text(
                'Sinkron tidak pernah menyentuh catatan, bookmark, atau sorotan.',
                style: AppText.meta.copyWith(color: AppTokens.textFaint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
