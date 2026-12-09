import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' show DioException;
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/network/api_client.dart';
import '../../core/services/storage_service.dart';
import '../../features/settings/settings_store.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/zoom_chip.dart';

/// Layar tafsiran satu ayat. Tipografi, cubit-zoom, dan chip "Aa" sama dengan
/// layar Baca. Tafsiran yang pernah dibuka disimpan lokal sehingga tetap tampil
/// saat offline; teks baru diambil dari backend dan menggantikan cache.
class CommentaryScreen extends StatefulWidget {
  const CommentaryScreen({
    super.key,
    required this.reference,
    required this.bookId,
    required this.chapter,
    required this.verse,
    this.endVerse,
    this.api,
    this.storage,
    this.settings,
  });

  final String reference;
  final int bookId;
  final int chapter;
  final int verse;

  /// Ayat akhir bila tafsiran dibuka untuk rentang multi-pilih.
  final int? endVerse;

  /// Hanya untuk test; `null` berarti pakai service dari [AppScope].
  final ApiClient? api;
  final StorageService? storage;
  final SettingsStore? settings;

  @override
  State<CommentaryScreen> createState() => _CommentaryScreenState();
}

class _CommentaryScreenState extends State<CommentaryScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();
  StorageService? _storage;
  Commentary? _commentary;
  bool _loading = true;
  bool _started = false;
  String? _error;

  /// Geser kanan > [ _backSwipeDistance] px lalu angkat jari = kembali.
  static const _backSwipeDistance = 80.0;

  /// Geseran seleksi teks (tekan lama lalu geser) tidak dihitung kembali.
  static const _backSwipeMaxMs = 700;

  /// Chip ukuran teks melayang: redup kalau tidak ada gerakan.
  static const _fadedOpacity = 0.2;
  double _zoomOpacity = 1;
  Timer? _zoomIdle;

  final _pointers = <int, Offset>{};
  double _pinchStartDistance = 0;
  double _pinchStartScale = 1;
  bool _pinching = false;
  bool _pinchHappened = false;
  double? _swipeStartX;
  int _swipeAt = 0;

  String get _cacheKey {
    final end = widget.endVerse;
    final span = end != null && end > widget.verse ? '-$end' : '';
    return 'commentary_v1_${widget.bookId}_${widget.chapter}_'
        '${widget.verse}$span.json';
  }

  SettingsStore get _settings =>
      widget.settings ?? AppScope.of(context).settings;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _storage ??= widget.storage ?? AppScope.of(context).storage;
    if (!_started) {
      _started = true;
      _load();
    }
  }

  @override
  void initState() {
    super.initState();
    _pokeZoom();
  }

  @override
  void dispose() {
    _zoomIdle?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final storage = _storage!;
    Uint8List? bytes;
    try {
      bytes = await storage.readFile(_cacheKey);
    } catch (_) {
      // Cache rusak/tidak terbaca: anggap belum ada.
    }
    if (bytes != null) {
      try {
        final data = jsonDecode(utf8.decode(bytes));
        if (data is Map<String, dynamic> && mounted) {
          setState(() {
            _commentary = Commentary.fromJson(data);
            _loading = false;
          });
        }
      } catch (_) {
        // Cache rusak: lanjut ambil dari jaringan.
      }
    }

    try {
      final fresh = await _api.commentary(
        bookId: widget.bookId,
        chapter: widget.chapter,
        verse: widget.verse,
        endVerse: widget.endVerse,
      );
      if (!mounted) return;
      setState(() {
        _commentary = fresh;
        _loading = false;
        _error = null;
      });
      unawaited(
        storage.saveFile(_cacheKey, utf8.encode(jsonEncode(fresh.toJson()))),
      );
    } catch (error) {
      if (!mounted) return;
      final notFound =
          error is DioException && error.response?.statusCode == 404;
      setState(() {
        _loading = false;
        if (_commentary == null) {
          if (notFound) {
            // Jangan tampilkan pesan koneksi untuk ayat yang memang kosong.
            _error = 'Belum ada tafsiran untuk ${widget.reference}.';
          } else {
            final range = widget.endVerse != null &&
                widget.endVerse! > widget.verse;
            _error =
                'Tidak ada koneksi. Tafsiran ${range ? 'rentang' : 'ayat'} '
                'ini belum pernah dibuka, jadi belum tersimpan di perangkat.';
          }
        }
      });
    }
  }

  /// Tampilkan chip lagi, lalu redupkan setelah 2 detik tanpa gerakan.
  void _pokeZoom() {
    _zoomIdle?.cancel();
    if (_zoomOpacity != 1) setState(() => _zoomOpacity = 1);
    _zoomIdle = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _zoomOpacity = _fadedOpacity);
    });
  }

  // Listener mentah dipakai supaya SelectableText tidak memenangkan arena
  // gestur horizontal; cubit dua jari memakai jalur yang sama.
  void _onPointerDown(PointerDownEvent event) {
    _pokeZoom();
    if (_pointers.isEmpty) {
      _swipeStartX = event.position.dx;
      _swipeAt = event.timeStamp.inMilliseconds;
      _pinchHappened = false;
    }
    _pointers[event.pointer] = event.position;
    if (_pointers.length != 2) return;
    final points = _pointers.values.toList();
    _pinchStartDistance = (points.first - points.last).distance;
    _pinchStartScale = _settings.textScale;
    setState(() {
      _pinching = true;
      _pinchHappened = true;
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.position;
    if (!_pinching || _pointers.length != 2 || _pinchStartDistance <= 0) return;
    _pokeZoom();
    final points = _pointers.values.toList();
    final distance = (points.first - points.last).distance;
    _settings.previewTextScale(
      _pinchStartScale * distance / _pinchStartDistance,
    );
  }

  void _onPointerEnd(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    if (_pinching) {
      _settings.commitTextScale();
      setState(() => _pinching = false);
      return;
    }
    final startX = _swipeStartX;
    _swipeStartX = null;
    if (startX == null || _pinchHappened) return;
    final elapsed = event.timeStamp.inMilliseconds - _swipeAt;
    if (event.position.dx - startX > _backSwipeDistance &&
        elapsed < _backSwipeMaxMs) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        final settings = _settings;
        return Scaffold(
          appBar: const AppTopBar(title: 'Tafsiran', showBack: true),
          body: Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  onPointerDown: _onPointerDown,
                  onPointerMove: _onPointerMove,
                  onPointerUp: _onPointerEnd,
                  onPointerCancel: _onPointerEnd,
                  child: _buildBody(context, settings.textScale),
                ),
              ),
              if (_commentary != null)
                Positioned(
                  right: AppTokens.space16,
                  bottom: AppTokens.space12,
                  child: AnimatedOpacity(
                    opacity: _zoomOpacity,
                    duration: const Duration(milliseconds: 300),
                    child: ZoomChip(
                      percent: settings.zoomPercent,
                      onTap: () {
                        settings.cycleZoom();
                        _pokeZoom();
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _blockView(
    BuildContext context,
    CommentaryBlock block,
    double textScale,
  ) {
    return Padding(
      // Indentasi outline: I. > . > (1) > [1]. Penomoran dari sumber
      // dipertahankan; kedalaman dibatasi agar teks tetap terbaca di layar
      // sempit.
      padding: EdgeInsets.only(
        left: block.depth.clamp(0, 4) * 12.0,
        top: block.type == 'heading'
            ? AppTokens.space16
            : AppTokens.space8,
      ),
      child: SelectableText(
        block.text,
        textAlign: block.type == 'heading'
            ? TextAlign.center
            : TextAlign.start,
        style: block.type == 'heading'
            ? AppText.pericope.copyWith(fontSize: AppTokens.fs17 * textScale)
            : AppText.verse.copyWith(
                fontSize: AppTokens.fs16 * textScale,
                color: AppTokens.textOf(context),
              ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, double textScale) {
    final commentary = _commentary;
    if (commentary != null) {
      return SingleChildScrollView(
        // Saat mencubit, daftar tidak boleh ikut menggulir.
        physics: _pinching ? const NeverScrollableScrollPhysics() : null,
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space16,
          AppTokens.space16,
          AppTokens.space32,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.reference,
              style: AppText.meta11.copyWith(
                color: AppTokens.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            // Rentang: satu bagian per perikop, tanpa tafsiran yang berulang.
            if (commentary.sections.isNotEmpty)
              for (final section in commentary.sections) ...[
                if (commentary.sections.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: AppTokens.space20),
                    child: Text(
                      section.reference,
                      style: AppText.meta11.copyWith(
                        color: AppTokens.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                for (final block in section.blocks)
                  _blockView(context, block, textScale),
              ]
            else
              for (final block in commentary.blocks)
                _blockView(context, block, textScale),
          ],
        ),
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Padding(
      padding: const EdgeInsets.all(AppTokens.space24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _error ?? 'Tafsiran tidak bisa dimuat.',
            textAlign: TextAlign.center,
            style: AppText.body14.copyWith(color: AppTokens.textOf(context)),
          ),
          const SizedBox(height: AppTokens.space16),
          FilledButton(
            onPressed: () {
              setState(() {
                _loading = true;
                _error = null;
              });
              _load();
            },
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
