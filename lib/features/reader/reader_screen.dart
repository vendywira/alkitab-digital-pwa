import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';
import 'package:mobx/mobx.dart' show Computed;

import '../../app/routes/app_shell.dart' show tabSwipeEdge;
import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/kit.dart';
import '../../shared/widgets/sheet.dart';
import '../../shared/widgets/zoom_chip.dart';
import '../audio_player/audio_sheet.dart';
import '../notes/manage_tags_sheet.dart';
import '../settings/translation_sheet.dart';
import 'action_sheet.dart';
import 'highlight_store.dart';
import 'reference_picker_sheet.dart';
import 'share_sheet.dart';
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

  /// Indeks warna sorotan dan set bookmark. Keduanya dihitung ulang hanya saat
  /// daftar terkait berubah, bukan setiap rebuild layar.
  Computed<Map<int, Color?>>? _highlightColors;
  Computed<Set<int>>? _bookmarkedVerseIds;
  HighlightStore? _highlightColorsSource;

  @override
  void initState() {
    super.initState();
    _pokeZoom();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = AppScope.of(context).highlights;
    if (identical(store, _highlightColorsSource)) return;
    _highlightColorsSource = store;
    _highlightColors = Computed(() {
      final colors = <int, Color?>{};
      for (final h in store.highlights) {
        for (final id in highlightVerseIds(h)) {
          colors[id] = swatchColor(h.color);
        }
      }
      return colors;
    });
    _bookmarkedVerseIds = Computed(
      () => {for (final b in store.bookmarks) b.verseId},
    );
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
        // Judul/breadcrumb punya Observer sendiri di app bar: guliran yang
        // hanya mengganti breadcrumb tidak perlu membangun ulang daftar ayat.
        // Sorotan/bookmark dibaca di Observer tiap baris (lihat VerseList),
        // bukan di sini: kalau dibaca di sini, satu klik bookmark membangun
        // ulang seluruh Scaffold, app bar, dan daftar ayat.
        // Snapshot di dalam builder: membaca isi ObservableList mendaftarkan
        // Observer sebagai pendengar, bukan hanya membaca referensinya.
        return Scaffold(
          appBar: _ReaderAppBar(
            onOpenPicker: () => showReferencePicker(context),
            onOpenAudio: () => showAudioSheet(context),
            onOpenTranslation: () => showTranslationSheet(context),
          ),
          body: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    // Saat ganti pasal, daftar lama tetap tampil sampai ayat
                    // baru siap; spinner hanya untuk layar yang benar-benar
                    // kosong. Ini menghindari kedip di perangkat lambat.
                    child: bible.isLoading && verses.isEmpty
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
                                onNotification: (n) {
                                  // Per frame cukup sekali di awal/akhir;
                                  // Timer baru tiap update bikin GC churn.
                                  if (n is ScrollStartNotification ||
                                      n is ScrollEndNotification) {
                                    _pokeZoom();
                                  }
                                  return false;
                                },
                                child: VerseList(
                                  verses: verses,
                                  highlightColorOf: (id) =>
                                      _highlightColors!.value[id],
                                  isBookmarked: (id) =>
                                      _bookmarkedVerseIds!.value.contains(id),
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
                                  onReadingPosition:
                                      scope.settings.saveReadingPosition,
                                  onLoadMore: bible.appendNextChapter,
                                  onLoadPrevious: bible.hasPreviousChapter
                                      ? bible.prependPreviousChapter
                                      : null,
                                  hasMore: bible.hasNextChapter,
                                  focusVerse: bible.focusVerse,
                                  focusChapter: bible.focusChapter,
                                  focusBookId: bible.focusBookId,
                                  focusToken: bible.focusToken,
                                  // Status audio dibaca langsung oleh VerseList
                                  // lewat Observer per baris; pergantian ayat
                                  // audio tidak merebuild layar ini.
                                  audio: scope.audio,
                                  textScale: scope.settings.textScale,
                                  // ponytail: physics default (clamping di
                                  // Android). BouncingScrollPhysics bikin drag
                                  // di test/overscroll kena assert layout;
                                  // coba lagi kalau Flutter sudah beres.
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
                      reference: referenceRangeOf(
                        bible.books,
                        bible.selectionBookId,
                        bible.selectionChapter,
                        bible.rangeStart,
                        bible.rangeEnd,
                      ),
                      count: bible.rangeEnd - bible.rangeStart + 1,
                      onHighlight: () async {
                        final ids = [
                          for (final v in verses)
                            if (bible.inRange(v)) v.id,
                        ];
                        // Tag opsional ada di sheet yang sama, seperti sheet
                        // aksi satu ayat; tidak ada tombol Tag terpisah.
                        final color = await showRangeHighlightSheet(
                          context,
                          verseIds: ids,
                        );
                        if (color == null) return;
                        await scope.highlights.setHighlights(
                          ids,
                          color.isEmpty ? null : color,
                        );
                        bible.clearSelection();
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
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              existed
                                  ? 'Bookmark dihapus'
                                  : 'Ayat ditandai sebagai bookmark',
                            ),
                            // Tag tetap opsional: hanya bila pengguna mau.
                            action: existed
                                ? null
                                : SnackBarAction(
                                    label: 'Beri tag',
                                    onPressed: () => showManageTagsSheet(
                                      context,
                                      verseIds: ids,
                                    ),
                                  ),
                          ),
                        );
                      },
                      onCommentary: () {
                        final first = verses
                            .where((v) => bible.inRange(v))
                            .firstOrNull;
                        if (first == null) return;
                        final ref = referenceRangeOf(
                          bible.books,
                          bible.selectionBookId,
                          bible.selectionChapter,
                          bible.rangeStart,
                          bible.rangeEnd,
                        );
                        final end = bible.rangeEnd;
                        bible.clearSelection();
                        context.push(
                          '/tafsiran/${first.bookId}/${first.chapter}/'
                          '${first.verse}?ref=${Uri.encodeComponent(ref)}'
                          '${end > first.verse ? '&end=$end' : ''}',
                        );
                      },
                      onShare: () {
                        final selected = [
                          for (final v in verses)
                            if (bible.inRange(v)) v,
                        ];
                        final first = selected.firstOrNull;
                        if (first == null) return;
                        final ref = referenceRangeOf(
                          bible.books,
                          bible.selectionBookId,
                          bible.selectionChapter,
                          bible.rangeStart,
                          bible.rangeEnd,
                        );
                        final text = selected
                            .map((v) => v.verseText.trim())
                            .join(' ');
                        final end = bible.rangeEnd;
                        final translationId = scope.downloads.activeTranslation;
                        final translation = scope.bible.translation;
                        bible.clearSelection();
                        showShareSheet(
                          context,
                          reference: ref,
                          verseText: text,
                          translationId: translationId,
                          bookId: first.bookId,
                          chapter: first.chapter,
                          verse: first.verse,
                          endVerse: end != first.verse ? end : null,
                          translation: translation,
                        );
                      },
                      onListen:
                          scope.audio.hasTimings &&
                              scope.audio.supportsBook(
                                bible.selectionBookId,
                                bible.testamentOf(bible.selectionBookId),
                              )
                          ? () {
                              final first = verses
                                  .where((v) => bible.inRange(v))
                                  .firstOrNull;
                              if (first == null) return;
                              final end = bible.rangeEnd;
                              bible.clearSelection();
                              // Rentang diputar utuh: berhenti setelah ayat
                              // terakhir yang dipilih.
                              unawaited(
                                scope.audio.playVerse(
                                  translationId:
                                      scope.downloads.activeTranslation,
                                  bookId: first.bookId,
                                  chapter: first.chapter,
                                  verse: first.verse,
                                  endVerse: end,
                                ),
                              );
                              showAudioSheet(
                                context,
                                bookId: first.bookId,
                                chapter: first.chapter,
                              );
                            }
                          : null,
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
                    child: ZoomChip(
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

/// App bar baca dengan Observer sendiri. Breadcrumb berubah ~10x/detik saat
/// menggulir; kalau dibaca di Observer utama, seluruh daftar ayat ikut dibangun
/// ulang dan guliran terasa berat di perangkat lambat.
class _ReaderAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ReaderAppBar({
    required this.onOpenPicker,
    required this.onOpenAudio,
    required this.onOpenTranslation,
  });

  final VoidCallback onOpenPicker;
  final VoidCallback onOpenAudio;
  final VoidCallback onOpenTranslation;

  @override
  Size get preferredSize => const Size.fromHeight(AppTokens.appBarHeight);

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Observer(
      builder: (_) {
        final bible = scope.bible;
        return AppTopBar(
          leading: _Breadcrumb(label: bible.title, onTap: onOpenPicker),
          actions: [
            if (scope.audio.hasAudio &&
                scope.audio.supportsBook(
                  bible.currentBook?.id ?? 0,
                  bible.currentBook?.testament,
                ))
              _AudioChip(onTap: onOpenAudio),
            _TranslationChip(
              label: scope.settings.translation,
              onTap: onOpenTranslation,
            ),
          ],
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

/// Bar bawah saat memilih rentang.
///
/// Baris atas menjelaskan apa yang dipilih (referensi + jumlah ayat) dengan
/// tombol tutup; baris bawah berisi aksi berlabel supaya ikon tidak ambigu.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.reference,
    required this.count,
    required this.onHighlight,
    required this.onNote,
    required this.onBookmark,
    required this.onCommentary,
    required this.onShare,
    required this.onListen,
    required this.onCancel,
  });

  final String reference;
  final int count;
  final VoidCallback onHighlight;
  final VoidCallback onNote;
  final VoidCallback onBookmark;
  final VoidCallback onCommentary;
  final VoidCallback onShare;

  /// Null bila audio tidak tersedia untuk kitab ini.
  final VoidCallback? onListen;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space8,
        AppTokens.space8,
        AppTokens.space8,
      ),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        border: Border(top: BorderSide(color: AppTokens.borderOf(context))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardRef.copyWith(
                    fontSize: AppTokens.fs12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.space6),
              Text(
                '$count ayat',
                style: AppText.meta11.copyWith(color: AppTokens.textSoft),
              ),
              GestureDetector(
                key: const Key('range-cancel'),
                onTap: onCancel,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.space8),
                  child: Icon(
                    Icons.close,
                    size: 20,
                    color: AppTokens.textSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          Row(
            children: [
              _BarButton(
                key: const Key('range-highlight'),
                icon: Icons.brush_outlined,
                label: 'Sorot',
                filled: true,
                onTap: onHighlight,
              ),
              _BarButton(
                key: const Key('range-note'),
                icon: Icons.edit_outlined,
                label: 'Catatan',
                onTap: onNote,
              ),
              _BarButton(
                key: const Key('range-bookmark'),
                icon: Icons.bookmark_border,
                label: 'Bookmark',
                onTap: onBookmark,
              ),
              _BarButton(
                key: const Key('range-commentary'),
                icon: Icons.menu_book_outlined,
                label: 'Tafsir',
                onTap: onCommentary,
              ),
              _BarButton(
                key: const Key('range-share'),
                icon: Icons.ios_share,
                label: 'Bagikan',
                onTap: onShare,
              ),
              _BarButton(
                key: const Key('range-listen'),
                icon: Icons.headphones_outlined,
                label: 'Dengar',
                onTap: onListen,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Aksi bar: ikon di atas label, ikon saja sulit ditebak tanpa teks.
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.filled = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final iconColor = !enabled
        ? AppTokens.textFaint
        : filled
        ? Colors.white
        : AppTokens.primary;
    final labelColor = !enabled
        ? AppTokens.textFaint
        : filled
        ? Colors.white
        : AppTokens.textOf(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 46,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: filled ? AppTokens.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radius10),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) Icon(icon, size: 18, color: iconColor),
              if (icon != null) const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppText.meta10.copyWith(
                      fontSize: AppTokens.fs10,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pilih warna sorotan untuk rentang terpilih, dengan tag opsional seperti
/// sheet aksi satu ayat. String kosong = hapus sorotan.
Future<String?> showRangeHighlightSheet(
  BuildContext context, {
  required List<int> verseIds,
}) {
  final store = AppScope.of(context).highlights;
  return showAppSheet<String>(
    context,
    title: 'Sorot ayat terpilih',
    child: Observer(
      builder: (sheetContext) {
        bool taggedEverywhere(int tagId) =>
            verseIds.isNotEmpty &&
            verseIds.every(
              (id) => (store.tagsByVerse[id] ?? const <TagRow>[]).any(
                (t) => t.id == tagId,
              ),
            );
        Future<void> toggleTag(int tagId) async {
          for (final id in verseIds) {
            final ids = [
              for (final t in store.tagsByVerse[id] ?? const <TagRow>[]) t.id,
            ];
            ids.contains(tagId) ? ids.remove(tagId) : ids.add(tagId);
            await store.setVerseTags(id, ids);
          }
        }

        return Column(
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
            const SizedBox(height: AppTokens.space16),
            Text(
              'Tag (opsional)',
              style: AppText.meta11.copyWith(fontSize: AppTokens.fs12),
            ),
            const SizedBox(height: AppTokens.space8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final t in store.tags)
                    TagChip(
                      key: Key('range-tag-${t.id}'),
                      label: '#${t.name}',
                      selected: taggedEverywhere(t.id),
                      onTap: () => toggleTag(t.id),
                    ),
                  TagChip(
                    key: const Key('range-tag-add'),
                    label: '+ Tag',
                    onTap: () =>
                        showManageTagsSheet(sheetContext, verseIds: verseIds),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space16),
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
        );
      },
    ),
  );
}
