import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes/app_shell.dart' show tabSwipeEdge;
import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/sheet.dart';
import '../audio_player/audio_sheet.dart';
import '../notes/manage_tags_sheet.dart';
import '../settings/translation_sheet.dart';
import 'action_sheet.dart';
import 'reference_picker_sheet.dart';
import 'verse_list.dart';

const Map<String, Color> highlightSwatches = {
  'yellow': AppTokens.highlight,
  'green': AppTokens.swatchGreen,
  'blue': AppTokens.swatchBlue,
  'pink': AppTokens.swatchPink,
};

Color? swatchColor(String? name) =>
    name == null ? null : highlightSwatches[name];
String bookNameOf(List<BookRow> books, int bookId) =>
    books.where((b) => b.id == bookId).map((b) => b.name).firstOrNull ?? 'Ayat';

String referenceOf(List<BookRow> books, VerseRow v) {
  return '${bookNameOf(books, v.bookId)} ${v.chapter}:${v.verse}';
}

String referenceRangeOf(
  List<BookRow> books,
  int bookId,
  int chapter,
  int start,
  int end,
) {
  final name = books
      .where((b) => b.id == bookId)
      .map((b) => b.name)
      .firstOrNull;
  final verses = start == end ? '$start' : '$start–$end';
  return '${name ?? 'Ayat'} $chapter:$verses';
}

/// Layar Baca: breadcrumb navy, judul perikop, daftar ayat, chip zoom.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final _pointers = <int, Offset>{};
  double _pinchStartDistance = 0;
  double _pinchStartScale = 1;
  bool _pinching = false;

  /// Geser satu jari setelah cubit tidak boleh membalik pasal.
  bool _suppressSwipe = false;

  /// Titik awal geser: geseran dari tepi layar dipakai untuk pindah tab.
  double _swipeStartX = 0;

  /// Chip ukuran teks melayang: redup kalau tidak ada gerakan.
  static const _fadedOpacity = 0.2;
  double _zoomOpacity = 1;
  Timer? _zoomIdle;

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

  /// Tampilkan chip lagi, lalu redupkan setelah 2 detik tanpa gerakan.
  void _pokeZoom() {
    _zoomIdle?.cancel();
    if (_zoomOpacity != 1) setState(() => _zoomOpacity = 1);
    _zoomIdle = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _zoomOpacity = _fadedOpacity);
    });
  }

  void _onPointerDown(PointerDownEvent event) {
    _pokeZoom();
    if (_pointers.isEmpty) _swipeStartX = event.position.dx;
    _pointers[event.pointer] = event.position;
    if (_pointers.length != 2) return;
    final points = _pointers.values.toList();
    _pinchStartDistance = (points.first - points.last).distance;
    _pinchStartScale = AppScope.of(context).settings.textScale;
    setState(() {
      _pinching = true;
      _suppressSwipe = true;
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.position;
    if (!_pinching || _pointers.length != 2 || _pinchStartDistance <= 0) return;
    _pokeZoom();
    final points = _pointers.values.toList();
    final distance = (points.first - points.last).distance;
    AppScope.of(context).settings.previewTextScale(
      _pinchStartScale * distance / _pinchStartDistance,
    );
  }

  void _onPointerEnd(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (!_pinching || _pointers.length > 1) return;
    AppScope.of(context).settings.commitTextScale();
    setState(() => _pinching = false);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Observer(
      builder: (_) {
        final bible = scope.bible;
        final verses = bible.verses.toList();
        // Dibaca di dalam Observer supaya judul, penyorotan, dan daftar ayat
        // ikut berubah saat pasal diganti.
        final colors = <int, Color?>{
          for (final h in scope.highlights.highlights)
            h.verseId: swatchColor(h.color),
        };
        // Audio boleh menyorot selama pasal yang diputar termuat di daftar.
        // Jangan bergantung pada breadcrumb: guliran transien bisa sempat
        // menunjuk pasal sebelumnya dan mematikan sorotan/gulir audio.
        final audioHere =
            scope.audio.activeBookId > 0 &&
            verses.any(
              (v) =>
                  v.bookId == scope.audio.activeBookId &&
                  v.chapter == scope.audio.activeChapter,
            );
        // Snapshot di dalam builder: membaca isi ObservableList mendaftarkan
        // Observer sebagai pendengar, bukan hanya membaca referensinya.
        return Scaffold(
          appBar: AppTopBar(
            leading: _Breadcrumb(
              label: bible.title,
              onTap: () => showReferencePicker(context),
            ),
            actions: [
              if (scope.audio.hasAudio &&
                  scope.audio.supportsBook(
                    bible.currentBook?.id ?? 0,
                    bible.currentBook?.testament,
                  ))
                _AudioChip(onTap: () => showAudioSheet(context)),
              _TranslationChip(
                label: scope.settings.translation,
                onTap: () => showTranslationSheet(context),
              ),
            ],
          ),
          body: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: bible.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : Listener(
                            onPointerDown: _onPointerDown,
                            onPointerMove: _onPointerMove,
                            onPointerUp: _onPointerEnd,
                            onPointerCancel: _onPointerEnd,
                            child: GestureDetector(
                              onHorizontalDragEnd: (d) {
                                if (_suppressSwipe) {
                                  _suppressSwipe = false;
                                  return;
                                }
                                if (_pinching) return;
                                // Geseran dari tepi = pindah tab, bukan pasal.
                                final width = MediaQuery.sizeOf(context).width;
                                if (_swipeStartX < tabSwipeEdge ||
                                    _swipeStartX > width - tabSwipeEdge) {
                                  return;
                                }
                                final v = d.primaryVelocity ?? 0;
                                if (v < -200) bible.openChapter(1);
                                if (v > 200) bible.openChapter(-1);
                              },
                              child: NotificationListener<ScrollNotification>(
                                onNotification: (_) {
                                  _pokeZoom();
                                  return false;
                                },
                                child: VerseList(
                                  verses: verses,
                                  highlightColorOf: (id) => colors[id],
                                  bookmarkedVerseIds: {
                                    for (final b in scope.highlights.bookmarks)
                                      b.verseId,
                                  },
                                  isSelected: bible.inRange,
                                  onTapVerse: (v) {
                                    if (bible.multiSelect) {
                                      bible.extendSelection(
                                        v.verse,
                                        bookId: v.bookId,
                                        chapter: v.chapter,
                                      );
                                      return;
                                    }
                                    showVerseActions(
                                      context,
                                      verse: v,
                                      reference: referenceOf(bible.books, v),
                                    );
                                  },
                                  onLongPressVerse: (v) {
                                    if (bible.multiSelect) {
                                      bible.extendSelection(
                                        v.verse,
                                        bookId: v.bookId,
                                        chapter: v.chapter,
                                      );
                                    } else {
                                      bible.startSelection(
                                        v.verse,
                                        bookId: v.bookId,
                                        chapter: v.chapter,
                                      );
                                    }
                                  },
                                  onChapterVisible: bible.showChapter,
                                  onLoadMore: bible.appendNextChapter,
                                  onLoadPrevious: bible.hasPreviousChapter
                                      ? bible.prependPreviousChapter
                                      : null,
                                  hasMore: bible.hasNextChapter,
                                  focusVerse: bible.focusVerse,
                                  focusChapter: bible.focusChapter,
                                  focusBookId: bible.focusBookId,
                                  focusToken: bible.focusToken,
                                  activeVerse: audioHere
                                      ? scope.audio.activeVerse
                                      : 0,
                                  activeChapter: audioHere
                                      ? scope.audio.activeChapter
                                      : 0,
                                  activeBookId: audioHere
                                      ? scope.audio.activeBookId
                                      : 0,
                                  activeToken: scope.audio.recenterToken,
                                  followAudio: scope.audio.followAudio,
                                  onFollowAudio: scope.audio.setFollowAudio,
                                  textScale: scope.settings.textScale,
                                  physics: _pinching
                                      ? const NeverScrollableScrollPhysics()
                                      : null,
                                ),
                              ),
                            ),
                          ),
                  ),
                  if (bible.multiSelect)
                    _SelectionBar(
                      count: bible.rangeEnd - bible.rangeStart + 1,
                      onHighlight: () async {
                        final color = await showRangeHighlightSheet(context);
                        if (color == null) return;
                        final ids = [
                          for (final v in verses)
                            if (bible.inRange(v)) v.id,
                        ];
                        await scope.highlights.setHighlights(
                          ids,
                          color.isEmpty ? null : color,
                        );
                        bible.clearSelection();
                        // Opsi tag saat sorotan rentang baru dibuat.
                        if (color.isNotEmpty && context.mounted) {
                          await showManageTagsSheet(context, verseIds: ids);
                        }
                      },
                      onNote: () {
                        final first = verses
                            .where(
                              (v) =>
                                  v.verse == bible.rangeStart &&
                                  bible.inRange(v),
                            )
                            .firstOrNull;
                        if (first == null) return;
                        final ref = referenceRangeOf(
                          bible.books,
                          bible.bookId,
                          bible.chapter,
                          bible.rangeStart,
                          bible.rangeEnd,
                        );
                        final last = verses
                            .where(
                              (v) =>
                                  v.verse == bible.rangeEnd && bible.inRange(v),
                            )
                            .firstOrNull;
                        bible.clearSelection();
                        context.push(
                          '/catatan/baru?verseId=${first.id}'
                          '&endVerseId=${last?.id ?? first.id}'
                          '&ref=${Uri.encodeComponent(ref)}',
                        );
                      },
                      onBookmark: () async {
                        final first = verses
                            .where(
                              (v) =>
                                  v.verse == bible.rangeStart &&
                                  bible.inRange(v),
                            )
                            .firstOrNull;
                        if (first == null) return;
                        final last = verses
                            .where(
                              (v) =>
                                  v.verse == bible.rangeEnd && bible.inRange(v),
                            )
                            .firstOrNull;
                        final endId = last?.id;
                        final messenger = ScaffoldMessenger.of(context);
                        final existed =
                            scope.highlights.bookmarkAt(first.id) != null;
                        final ids = [
                          for (final v in verses)
                            if (bible.inRange(v)) v.id,
                        ];
                        await scope.highlights.toggleBookmark(
                          first.id,
                          endVerseId: endId == first.id ? null : endId,
                        );
                        bible.clearSelection();
                        // Bookmark rentang baru: tawarkan tag untuk semua ayat.
                        if (!existed && context.mounted) {
                          await showManageTagsSheet(context, verseIds: ids);
                        }
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              existed
                                  ? 'Bookmark dihapus'
                                  : 'Ayat ditandai sebagai bookmark',
                            ),
                          ),
                        );
                      },
                      onCancel: bible.clearSelection,
                    ),
                ],
              ),
              if (!bible.multiSelect && !bible.isLoading)
                Positioned(
                  right: AppTokens.space16,
                  bottom: AppTokens.space12,
                  child: AnimatedOpacity(
                    opacity: _zoomOpacity,
                    duration: const Duration(milliseconds: 300),
                    child: _ZoomChip(
                      percent: scope.settings.zoomPercent,
                      onTap: () {
                        scope.settings.cycleZoom();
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
              // Nama kitab panjang / layar sempit: perkecil huruf, jangan
              // dipotong dengan elipsis.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: AppText.breadcrumb,
                ),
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

/// Ikon headphone di app bar untuk membuka sheet audio pasal aktif.
class _AudioChip extends StatelessWidget {
  const _AudioChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('open-audio'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: const Center(
        child: Padding(
          padding: EdgeInsets.only(right: AppTokens.space10),
          child: Icon(
            Icons.headphones_outlined,
            size: 20,
            color: Colors.white,
          ),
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
            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
          ),
          child: Text(label, style: AppText.breadcrumbChip),
        ),
      ),
    );
  }
}

/// Chip "Aa 100%" melayang di atas daftar ayat, berbentuk kapsul seperti
/// semula; meredup sendiri saat tidak ada gerakan.
class _ZoomChip extends StatelessWidget {
  const _ZoomChip({required this.percent, required this.onTap});

  final int percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('reader-zoom'),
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
          mainAxisSize: MainAxisSize.min,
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
    );
  }
}

/// Bar bawah saat memilih rentang: jumlah ayat + Sorot / Catatan / Bookmark /
/// Batal.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onHighlight,
    required this.onNote,
    required this.onBookmark,
    required this.onCancel,
  });

  final int count;
  final VoidCallback onHighlight;
  final VoidCallback onNote;
  final VoidCallback onBookmark;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        border: Border(top: BorderSide(color: AppTokens.borderOf(context))),
      ),
      child: Row(
        children: [
          Text(
            '$count ayat',
            style: AppText.cardRef.copyWith(fontSize: AppTokens.fs12),
          ),
          const Spacer(),
          _BarButton(
            key: const Key('range-highlight'),
            label: 'Sorot',
            filled: true,
            onTap: onHighlight,
          ),
          const SizedBox(width: AppTokens.space6),
          _BarButton(
            key: const Key('range-note'),
            label: 'Catatan',
            onTap: onNote,
          ),
          const SizedBox(width: AppTokens.space6),
          _BarButton(
            key: const Key('range-bookmark'),
            icon: Icons.bookmark_border,
            onTap: onBookmark,
          ),
          const SizedBox(width: AppTokens.space6),
          _BarButton(
            key: const Key('range-cancel'),
            label: 'Batal',
            onTap: onCancel,
          ),
        ],
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    this.label,
    this.icon,
    required this.onTap,
    this.filled = false,
    super.key,
  });

  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? AppTokens.primary : AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radius10),
          border: filled ? null : Border.all(color: AppTokens.primary),
        ),
        child: icon != null
            ? Icon(
                icon,
                size: 18,
                color: filled ? Colors.white : AppTokens.primary,
              )
            : Text(
                label ?? '',
                style: AppText.buttonSm.copyWith(
                  color: filled ? Colors.white : AppTokens.primary,
                ),
              ),
      ),
    );
  }
}

/// Pilih warna sorotan untuk rentang terpilih. String kosong = hapus sorotan.
Future<String?> showRangeHighlightSheet(BuildContext context) {
  return showAppSheet<String>(
    context,
    title: 'Sorot ayat terpilih',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final entry in highlightSwatches.entries) ...[
              GestureDetector(
                key: Key('range-swatch-${entry.key}'),
                onTap: () => Navigator.of(context).pop(entry.key),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: entry.value,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: AppTokens.borderOf(context)),
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.space8),
            ],
          ],
        ),
        const SizedBox(height: AppTokens.space12),
        GestureDetector(
          key: const Key('range-swatch-clear'),
          onTap: () => Navigator.of(context).pop(''),
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTokens.surfaceOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: AppTokens.borderOf(context)),
            ),
            child: Text(
              'Hapus sorotan',
              style: AppText.body13.copyWith(color: AppTokens.danger),
            ),
          ),
        ),
      ],
    ),
  );
}
