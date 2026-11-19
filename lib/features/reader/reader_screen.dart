import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../settings/translation_sheet.dart';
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
  'yellow': AppTokens.highlight,
  'green': AppTokens.swatchGreen,
  'blue': AppTokens.swatchBlue,
  'pink': AppTokens.swatchPink,
};

Color? swatchColor(String? name) =>
    name == null ? null : highlightSwatches[name];

String referenceOf(List<BookRow> books, VerseRow v) {
  final name =
      books.where((b) => b.id == v.bookId).map((b) => b.name).firstOrNull;
  return '${name ?? 'Ayat'} ${v.chapter}:${v.verse}';
}

/// Layar Baca: breadcrumb navy, judul perikop, daftar ayat, chip zoom.
class ReaderScreen extends StatelessWidget {
  const ReaderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppTopBar(
        leading: _Breadcrumb(
          label: scope.bible.title,
          onTap: () => showReferencePicker(context),
        ),
        actions: [
          _TranslationChip(
            label: scope.settings.translation,
            onTap: () => showTranslationSheet(context),
          ),
        ],
      ),
      body: Observer(
        builder: (_) {
          final bible = scope.bible;
          final pericope =
              pericopeTitles[bible.title] ?? 'Pasal ${bible.chapter}';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: bible.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : GestureDetector(
                        onHorizontalDragEnd: (d) {
                          final v = d.primaryVelocity ?? 0;
                          if (v < -200) bible.openChapter(1);
                          if (v > 200) bible.openChapter(-1);
                        },
                        child: VerseList(
                          pericope: pericope,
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
              ),
              _ZoomRow(
                percent: scope.settings.zoomPercent,
                onTap: scope.settings.cycleZoom,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Pil "Kejadian 1 ▾" di app bar; ketuk → sheet Pilih Ayat.
class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        key: const Key('open-picker'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space10,
          vertical: AppTokens.space4,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.breadcrumb,
              ),
            ),
            const SizedBox(width: AppTokens.space6),
            Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: Colors.white.withValues(alpha: 0.70),
            ),
          ],
        ),
      ),
    );
  }
}

class _TranslationChip extends StatelessWidget {
  const _TranslationChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space8,
            vertical: AppTokens.space4,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radius6),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
            ),
          ),
          child: Text(label, style: AppText.breadcrumbChip),
        ),
      ),
    );
  }
}

/// Baris bawah 100 px: hint demo + chip "Aa 100%".
class _ZoomRow extends StatelessWidget {
  const _ZoomRow({required this.percent, required this.onTap});

  final int percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppTokens.zoomRowHeight,
      color: AppTokens.bgOf(context),
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'Demo: tarik chip, bukan cubit',
              maxLines: 2,
              style: AppText.meta11,
            ),
          ),
          const SizedBox(width: AppTokens.space8),
          GestureDetector(
            onTap: onTap,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
              decoration: BoxDecoration(
                color: AppTokens.surfaceOf(context),
                borderRadius: BorderRadius.circular(AppTokens.radius16),
                border: Border.all(color: AppTokens.borderOf(context)),
              ),
              child: Row(
                children: [
                  const Text(
                    'Aa',
                    style: TextStyle(
                      fontFamily: AppTokens.fontFamily,
                      fontSize: AppTokens.fs13,
                      fontWeight: FontWeight.bold,
                      color: AppTokens.primary,
                    ),
                  ),
                  const SizedBox(width: AppTokens.space4),
                  Text('$percent%', style: AppText.meta11),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
