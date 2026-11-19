import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../shared/widgets/app_top_bar.dart';
import 'action_sheet.dart';
import 'reference_picker_sheet.dart';
import 'verse_list.dart';

const Map<String, String> pericopeTitles = {
  'Kejadian 1': 'Allah menciptakan langit dan bumi',
  'Mazmur 23': 'Tuhan, gembalaku yang baik',
  'Yohanes 3': 'Yesus dan Nikodemus',
  'Rut 1': 'Elimelekh pindah ke Moab',
};

const Map<String, Color> highlightSwatches = {
  'yellow': Color(0xFFFFF3C4),
  'green': Color(0xFFC8E6C9),
  'blue': Color(0xFFBBDEFB),
  'pink': Color(0xFFF8BBD0),
};

Color? swatchColor(String? name) =>
    name == null ? null : highlightSwatches[name];

String referenceOf(List<BookRow> books, VerseRow v) {
  final name = books.where((b) => b.id == v.bookId).map((b) => b.name).firstOrNull;
  return '${name ?? 'Ayat'} ${v.chapter}:${v.verse}';
}

/// Layar Baca: app bar navy, judul perikop, daftar ayat, chip zoom.
class ReaderScreen extends StatelessWidget {
  const ReaderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Observer(
      builder: (_) {
        final bible = scope.bible;
        final pericope =
            pericopeTitles[bible.title] ?? 'Pasal ${bible.chapter}';
        return Scaffold(
          appBar: AppTopBar(
            title: bible.title,
            actions: [
              _TranslationChip(label: bible.translation),
              IconButton(
                icon: const Icon(Icons.search, size: 22),
                tooltip: 'Cari',
                onPressed: () => context.go('/cari'),
              ),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  AppTokens.space12,
                  AppTokens.space16,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        pericope,
                        style: AppText.pericope,
                      ),
                    ),
                    const SizedBox(width: AppTokens.space8),
                    _ZoomChip(
                      percent: scope.settings.zoomPercent,
                      onTap: scope.settings.cycleZoom,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: bible.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : VerseList(
                        verses: bible.verses,
                        highlightColorOf: (id) {
                          for (final h in scope.highlights.highlights) {
                            if (h.verseId == id) return swatchColor(h.color);
                          }
                          return null;
                        },
                        isSelected: (v) =>
                            bible.rangeEnd > 0 &&
                            v.verse >= bible.rangeStart &&
                            v.verse <= bible.rangeEnd,
                        onTapVerse: (v) => showVerseActions(
                          context,
                          verse: v,
                          reference: referenceOf(bible.books, v),
                        ),
                      ),
              ),
              _ChapterBar(
                onPrev: () => bible.openChapter(-1),
                onNext: () => bible.openChapter(1),
                onPick: () => showReferencePicker(context),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TranslationChip extends StatelessWidget {
  const _TranslationChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        ),
        child: Text(
          label,
          style: AppText.meta.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ZoomChip extends StatelessWidget {
  const _ZoomChip({required this.percent, required this.onTap});

  final int percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Demo: tarik chip, bukan cubit',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTokens.primarySoft,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          ),
          child: Text(
            '$percent%',
            style: AppText.meta.copyWith(
              color: AppTokens.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChapterBar extends StatelessWidget {
  const _ChapterBar({
    required this.onPrev,
    required this.onNext,
    required this.onPick,
  });

  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space8,
        vertical: AppTokens.space6,
      ),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTokens.border)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Pasal sebelumnya',
            onPressed: onPrev,
          ),
          Expanded(
            child: TextButton(
              onPressed: onPick,
              child: const Text('Pilih Ayat'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Pasal berikutnya',
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}
