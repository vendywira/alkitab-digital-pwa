import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/network/api_client.dart';
import '../../core/services/storage_service.dart';
import '../../shared/widgets/app_top_bar.dart';

/// Layar tafsiran satu ayat. Tafsiran yang pernah dibuka disimpan lokal
/// sehingga tetap tampil saat offline; teks baru diambil dari backend dan
/// menggantikan cache bila berhasil.
class CommentaryScreen extends StatefulWidget {
  const CommentaryScreen({
    super.key,
    required this.reference,
    required this.bookId,
    required this.chapter,
    required this.verse,
    this.api,
    this.storage,
  });

  final String reference;
  final int bookId;
  final int chapter;
  final int verse;

  /// Hanya untuk test; `null` berarti pakai service dari [AppScope].
  final ApiClient? api;
  final StorageService? storage;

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

  String get _cacheKey =>
      'commentary_v1_${widget.bookId}_${widget.chapter}_${widget.verse}.json';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _storage ??= widget.storage ?? AppScope.of(context).storage;
    if (!_started) {
      _started = true;
      _load();
    }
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_commentary == null) {
          _error =
              'Tidak ada koneksi. Tafsiran ayat ini belum pernah dibuka, '
              'jadi belum tersimpan di perangkat.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Tafsiran', showBack: true),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final commentary = _commentary;
    if (commentary != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space24,
          AppTokens.space16,
          AppTokens.space24,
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
            for (final block in commentary.blocks)
              Padding(
                // Indentasi outline: I. > . > (1) > [1]. Penomoran dari
                // sumber dipertahankan; kedalaman dibatasi agar teks tetap
                // terbaca di layar sempit.
                padding: EdgeInsets.only(
                  left: block.depth.clamp(0, 4) * 12.0,
                  top: block.type == 'heading'
                      ? AppTokens.space20
                      : AppTokens.space8,
                ),
                child: SelectableText(
                  block.text,
                  style: block.type == 'heading'
                      ? AppText.pericope.copyWith(
                          fontSize: AppTokens.fs15,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                          color: AppTokens.textOf(context),
                        )
                      : AppText.body14.copyWith(
                          height: 1.6,
                          color: AppTokens.textOf(context),
                        ),
                ),
              ),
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
