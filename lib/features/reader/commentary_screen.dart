import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../core/network/api_client.dart';
import '../../shared/widgets/app_top_bar.dart';

/// Layar tafsiran satu ayat. Teks diambil dari backend (sumber SABDA) saat
/// dibuka; gagal jaringan bisa dicoba ulang tanpa menutup layar.
class CommentaryScreen extends StatefulWidget {
  const CommentaryScreen({
    super.key,
    required this.reference,
    required this.bookId,
    required this.chapter,
    required this.verse,
    this.api,
  });

  final String reference;
  final int bookId;
  final int chapter;
  final int verse;

  /// Hanya untuk test; `null` berarti pakai [ApiClient] biasa.
  final ApiClient? api;

  @override
  State<CommentaryScreen> createState() => _CommentaryScreenState();
}

class _CommentaryScreenState extends State<CommentaryScreen> {
  late Future<Commentary> _future = _load();

  Future<Commentary> _load() => (widget.api ?? ApiClient()).commentary(
    bookId: widget.bookId,
    chapter: widget.chapter,
    verse: widget.verse,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(title: 'Tafsiran', showBack: true),
      body: FutureBuilder<Commentary>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(AppTokens.space24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Tafsiran tidak bisa dimuat. Periksa koneksi lalu coba lagi.',
                    textAlign: TextAlign.center,
                    style: AppText.body14.copyWith(
                      color: AppTokens.textOf(context),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space16),
                  FilledButton(
                    onPressed: () => setState(() => _future = _load()),
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            );
          }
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
                for (final block in snapshot.data?.blocks ?? const [])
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
        },
      ),
    );
  }
}
