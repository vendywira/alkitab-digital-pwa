import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/services/audio_chapter_service.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet Audio Pasal: progress, -15/+15, kecepatan 1×, unduh audio.
///
/// [bookId]/[chapter] opsional: dipakai saat dibuka dari ayat di pasal yang
/// sudah ikut termuat di bawah daftar, supaya audio tidak selalu pasal app bar.
Future<void> showAudioSheet(
  BuildContext context, {
  int? bookId,
  int? chapter,
}) {
  final scope = AppScope.of(context);
  final store = scope.audio;
  final targetBook = bookId ?? scope.bible.bookId;
  final targetChapter = chapter ?? scope.bible.chapter;
  final bookName =
      scope.bible.books
          .where((b) => b.id == targetBook)
          .map((b) => b.name)
          .firstOrNull ??
      scope.bible.title;
  // Unduh di latar sejak sheet dibuka supaya saat tombol play ditekan audio
  // sudah lokal (play setelah unduhan panjang bisa ditolak kebijakan autoplay).
  unawaited(
    store.prepareChapter(
      translationId: scope.downloads.activeTranslation,
      bookId: targetBook,
      chapter: targetChapter,
    ),
  );
  return showAppSheet<void>(
    context,
    title: 'Audio Pasal',
    child: Observer(
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$bookName $targetChapter · ${scope.bible.translation}',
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
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                      activeTrackColor: AppTokens.primary,
                      inactiveTrackColor: AppTokens.primarySoft,
                      thumbColor: AppTokens.primary,
                    ),
                    child: Slider(
                      value: position.inMilliseconds
                          .clamp(0, total)
                          .toDouble(),
                      max: total.toDouble(),
                      onChanged: (v) => store.seekTo(
                        Duration(milliseconds: v.round()),
                      ),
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
                  // Sedang mengunduh: abaikan ketukan ganda.
                  if (store.downloading) return;
                  final key = AudioChapterService.audioKey(
                    store.audioId,
                    targetBook,
                    targetChapter,
                  );
                  final ended =
                      store.currentKey == key &&
                      (store.completed ||
                          (store.duration > Duration.zero &&
                              store.position >= store.duration));
                  if (ended) {
                    // Selesai: putar ulang dari awal, jangan lanjut dari akhir.
                    await store.toggleKey(key, mime: 'audio/mpeg');
                  } else if (store.currentKey != key) {
                    if (scope.bible.bookId != targetBook ||
                        scope.bible.chapter != targetChapter) {
                      await scope.bible.open(targetBook, targetChapter);
                    }
                    await store.playChapter(
                      translationId: scope.downloads.activeTranslation,
                      bookId: targetBook,
                      chapter: targetChapter,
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
                    store.playing &&
                            store.currentKey ==
                                AudioChapterService.audioKey(
                                  store.audioId,
                                  targetBook,
                                  targetChapter,
                                )
                        ? Icons.pause
                        : Icons.play_arrow,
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
          if (store.downloading)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.space8),
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: store.downloadProgress > 0
                        ? store.downloadProgress
                        : null,
                    minHeight: 6,
                    backgroundColor: AppTokens.primarySoft,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    store.downloadProgress > 0
                        ? 'Mengunduh ${(store.downloadProgress * 100).round()}%'
                        : 'Mengunduh audio…',
                    style: AppText.meta11,
                  ),
                ],
              ),
            ),
          if (store.hasTimings)
            SheetAction(
              icon: Icons.my_location,
              label: store.followAudio
                  ? 'Ikuti audio: aktif'
                  : 'Ikuti audio: nonaktif',
              onTap: () => store.setFollowAudio(!store.followAudio),
            ),
          if (store.activeVerse > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppTokens.space4),
              child: Text(
                'Sedang dibacakan: ayat ${store.activeVerse}',
                style: AppText.meta11.copyWith(color: AppTokens.primary),
              ),
            ),
        ],
      ),
    ),
  ).whenComplete(store.recenter);
}

String _clock(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}
