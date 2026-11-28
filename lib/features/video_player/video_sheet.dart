import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:video_player/video_player.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';
import 'video_store.dart';

/// Sheet video catatan: putar/jeda, geser timeline, dan atur kecepatan.
Future<void> showVideoSheet(
  BuildContext context, {
  required String storageKey,
  int? durationMs,
  String mime = 'video/webm',
}) {
  return showAppSheet<void>(
    context,
    title: 'Video Catatan',
    child: _VideoBody(
      storageKey: storageKey,
      mime: mime,
      fallbackMs: durationMs ?? 0,
    ),
  );
}

class _VideoBody extends StatefulWidget {
  const _VideoBody({
    required this.storageKey,
    required this.mime,
    required this.fallbackMs,
  });

  final String storageKey;
  final String mime;

  /// Durasi rekaman sebenarnya (wall-clock). MediaRecorder WebM tidak
  /// menyimpan metadata durasi, jadi pemutar bisa melaporkan 0/negatif.
  final int fallbackMs;

  @override
  State<_VideoBody> createState() => _VideoBodyState();
}

class _VideoBodyState extends State<_VideoBody> {
  VideoStore? _store;
  bool _loading = true;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _store?.close();
    super.dispose();
  }

  Future<void> _load() async {
    final scope = AppScope.of(context);
    final store = scope.video;
    _store = store;
    if (!_loading) setState(() => _loading = true);
    final url = await scope.storage.getMediaUrl(
      widget.storageKey,
      mime: widget.mime,
    );
    if (!mounted) {
      await store.close();
      return;
    }
    if (url.isEmpty) {
      setState(() {
        _loading = false;
        store.fail('File video tidak ditemukan di perangkat ini.');
      });
      return;
    }
    await store.open(url);
    if (!mounted) {
      await store.close();
      return;
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = _store ?? AppScope.of(context).video;
    return Observer(
      builder: (_) {
        if (_loading) {
          return const SizedBox(
            height: 180,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final controller = store.controller;
        if (store.error != null || controller == null || !store.ready) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                store.error ?? 'Video tidak bisa dibuka.',
                style: AppText.meta11.copyWith(color: AppTokens.danger),
              ),
              const SizedBox(height: AppTokens.space8),
              SheetAction(
                icon: Icons.refresh,
                label: 'Coba lagi',
                onTap: _load,
              ),
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _VideoStage(controller: controller, store: store),
            const SizedBox(height: AppTokens.space8),
            _VideoControls(
              controller: controller,
              store: store,
              fallbackMs: widget.fallbackMs,
            ),
          ],
        );
      },
    );
  }
}

/// Area gambar video; ketuk untuk putar/jeda.
class _VideoStage extends StatelessWidget {
  const _VideoStage({required this.controller, required this.store});

  final VideoPlayerController controller;
  final VideoStore store;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final ratio = value.isInitialized && value.aspectRatio > 0
            ? value.aspectRatio
            : 16 / 9;
        return GestureDetector(
          onTap: store.togglePlay,
          child: Container(
            height: 190,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Center(
                  child: AspectRatio(
                    aspectRatio: ratio,
                    child: VideoPlayer(controller),
                  ),
                ),
                if (!value.isPlaying)
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      value.position >= value.duration &&
                              value.duration > Duration.zero
                          ? Icons.replay
                          : Icons.play_arrow,
                      size: 32,
                      color: Colors.white,
                    ),
                  ),
                if (value.isBuffering)
                  const Positioned(
                    bottom: AppTokens.space8,
                    right: AppTokens.space8,
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Timeline + tombol putar/jeda + kecepatan.
class _VideoControls extends StatefulWidget {
  const _VideoControls({
    required this.controller,
    required this.store,
    required this.fallbackMs,
  });

  final VideoPlayerController controller;
  final VideoStore store;
  final int fallbackMs;

  @override
  State<_VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<_VideoControls> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final store = widget.store;
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        // Durasi dari pemutar dipakai bila valid; rekaman WebM hanya punya
        // durasi wall-clock, jadi pakai itu sebagai cadangan.
        final reported = value.duration.inMilliseconds;
        final totalMs = reported > 0 ? reported : widget.fallbackMs;
        final known = totalMs > 0;
        final max = known ? totalMs.toDouble() : 1.0;
        final position = (_dragging ?? value.position.inMilliseconds.toDouble())
            .clamp(0.0, known ? max : 0.0);
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: AppTokens.primary,
                inactiveTrackColor: AppTokens.primarySoft,
                thumbColor: AppTokens.primary,
              ),
              child: Slider(
                value: position,
                max: max,
                onChanged: known
                    ? (v) => setState(() => _dragging = v)
                    : null,
                onChangeEnd: known
                    ? (v) async {
                        await store.seekTo(Duration(milliseconds: v.round()));
                        if (mounted) setState(() => _dragging = null);
                      }
                    : null,
              ),
            ),
            Row(
              children: [
                Text(
                  _clock(Duration(milliseconds: position.round())),
                  style: AppText.meta11,
                ),
                Text(
                  ' / ${known ? _clock(Duration(milliseconds: totalMs)) : '—'}',
                  style: AppText.meta11.copyWith(color: AppTokens.textFaint),
                ),
                const Spacer(),
                IconButton(
                  tooltip: value.isPlaying ? 'Jeda' : 'Putar',
                  iconSize: 30,
                  visualDensity: VisualDensity.compact,
                  color: AppTokens.primary,
                  onPressed: store.togglePlay,
                  icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                ),
                const Spacer(),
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
                      '${_speedLabel(store.speed)}×',
                      style: AppText.buttonSm.copyWith(
                        color: AppTokens.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              'Video tersimpan offline · ketuk video untuk putar/jeda',
              style: AppText.meta11,
            ),
          ],
        );
      },
    );
  }
}

String _speedLabel(double speed) {
  final text = speed.toStringAsFixed(2);
  return text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

String _clock(Duration d) {
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}
