import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Audio Pasal: progress, -15/+15, kecepatan 1×, unduh audio.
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
            '${scope.bible.title} · ${scope.bible.translation}',
            style: AppText.meta11,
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
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: (position.inMilliseconds / total).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: AppTokens.primarySoft,
                      color: AppTokens.primary,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_clock(position), style: AppText.meta11),
                      Text(_clock(store.duration), style: AppText.meta11),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.space16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.replay_10, size: 22),
                color: AppTokens.primary,
                tooltip: '-15',
                onPressed: () => store.seekBy(-15),
              ),
              const SizedBox(width: AppTokens.space8),
              GestureDetector(
                onTap: () async {
                  final key =
                      'audio_${scope.bible.bookId}_${scope.bible.chapter}';
                  final ended =
                      store.completed ||
                      (store.duration > Duration.zero &&
                          store.position >= store.duration);
                  if (ended) {
                    // Selesai: putar ulang dari awal, jangan lanjut dari akhir.
                    await store.toggleKey(key, mime: 'audio/mpeg');
                  } else if (store.position == Duration.zero &&
                      !store.playing) {
                    await store.playChapter(
                      bookId: scope.bible.bookId,
                      chapter: scope.bible.chapter,
                    );
                  } else {
                    await store.toggle();
                  }
                },
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppTokens.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    store.playing ? Icons.pause : Icons.play_arrow,
                    size: 30,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.space8),
              IconButton(
                icon: const Icon(Icons.forward_10, size: 22),
                color: AppTokens.primary,
                tooltip: '+15',
                onPressed: () => store.seekBy(15),
              ),
              const SizedBox(width: AppTokens.space12),
              GestureDetector(
                onTap: store.cycleSpeed,
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(AppTokens.radius16),
                  ),
                  child: Text(
                    store.speed == 1 ? '1×' : '${store.speed}×',
                    style: AppText.buttonSm.copyWith(color: AppTokens.primary),
                  ),
                ),
              ),
            ],
          ),
          if (store.error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.space8),
              child: Text(
                store.error!,
                style: AppText.meta11.copyWith(color: AppTokens.danger),
              ),
            ),
          const SizedBox(height: AppTokens.space16),
          SheetAction(
            icon: Icons.download_outlined,
            label: 'Unduh audio pasal',
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Paket audio belum tersedia di server. Audio pasal hanya '
                    'bisa diputar bila paketnya sudah diunduh.',
                  ),
                ),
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
