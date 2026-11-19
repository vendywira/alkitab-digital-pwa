import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Audio Pasal: `Kejadian 1 · TB · 8:45`, -15/+15, kecepatan 1×.
Future<void> showAudioSheet(BuildContext context) {
  final scope = AppScope.of(context);
  final store = scope.audio;
  return showAppSheet<void>(
    context,
    title: 'Audio Pasal',
    child: Observer(
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${scope.bible.title} · ${scope.bible.translation} · 8:45',
            style: AppText.meta,
          ),
          const SizedBox(height: AppTokens.space16),
          StreamBuilder<Duration>(
            stream: scope.audioService.player.positionStream,
            builder: (context, snapshot) {
              final position = snapshot.data ?? store.position;
              final total = store.duration.inMilliseconds == 0
                  ? 1
                  : store.duration.inMilliseconds;
              return Column(
                children: [
                  LinearProgressIndicator(
                    value: (position.inMilliseconds / total).clamp(0.0, 1.0),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    backgroundColor: AppTokens.primarySoft,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(height: AppTokens.space6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_clock(position), style: AppText.meta),
                      Text(_clock(store.duration), style: AppText.meta),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.space12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.replay_10),
                tooltip: '-15',
                onPressed: () => store.seekBy(-15),
              ),
              IconButton.filled(
                iconSize: 32,
                style: IconButton.styleFrom(
                  backgroundColor: AppTokens.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(12),
                ),
                icon: Icon(store.playing ? Icons.pause : Icons.play_arrow),
                onPressed: () async {
                  if (store.position == Duration.zero && !store.playing) {
                    await store.playChapter();
                  } else {
                    await store.toggle();
                  }
                },
              ),
              IconButton(
                icon: const Icon(Icons.forward_10),
                tooltip: '+15',
                onPressed: () => store.seekBy(15),
              ),
              const SizedBox(width: AppTokens.space12),
              OutlinedButton(
                onPressed: store.cycleSpeed,
                child: Text(store.speed == 1 ? '1×' : '${store.speed}×'),
              ),
            ],
          ),
          if (store.error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.space8),
              child: Text(
                store.error!,
                style: AppText.meta.copyWith(color: Colors.red),
              ),
            ),
          const Divider(height: AppTokens.space24),
          SheetAction(
            icon: Icons.download_outlined,
            label: 'Unduh audio · 4,2 MB',
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Audio belum tersedia untuk diunduh.')),
              );
            },
          ),
        ],
      ),
    ),
  );
}

String _clock(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}
