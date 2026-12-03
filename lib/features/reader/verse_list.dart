import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart' as db;
import '../../shared/widgets/verse_row.dart';

/// Daftar ayat yang bisa berlanjut ke pasal/kitab berikutnya saat digulir.
class VerseList extends StatefulWidget {
  const VerseList({
    required this.verses,
    required this.highlightColorOf,
    this.bookmarkedVerseIds = const {},
    required this.isSelected,
    required this.onTapVerse,
    this.onLongPressVerse,
    this.onChapterVisible,
    this.onLoadMore,
    this.hasMore = false,
    this.focusVerse = 0,
    this.focusToken = 0,
    this.activeVerse = 0,
    this.activeChapter = 0,
    this.followAudio = true,
    this.onFollowAudio,
    this.textScale = 1.0,
    this.physics,
    super.key,
  });

  final List<db.VerseRow> verses;
  final Color? Function(int verseId) highlightColorOf;

  /// Ayat pertama tiap bookmark; penanda hanya di ayat itu.
  final Set<int> bookmarkedVerseIds;
  final bool Function(db.VerseRow verse) isSelected;
  final void Function(db.VerseRow verse) onTapVerse;

  /// Tekan lama untuk mulai memilih rentang ayat.
  final void Function(db.VerseRow verse)? onLongPressVerse;

  /// Dipanggil saat guliran masuk ke pasal lain (untuk breadcrumb).
  final void Function(int bookId, int chapter)? onChapterVisible;

  /// Dipanggil saat guliran mendekati ayat terakhir.
  final VoidCallback? onLoadMore;

  /// Masih ada pasal setelah yang terakhir dimuat.
  final bool hasMore;

  /// Ayat yang dibawa ke urutan teratas layar (0 = tidak ada).
  final int focusVerse;

  /// Berubah setiap ada permintaan fokus baru, walau ayatnya sama.
  final int focusToken;

  /// Nomor ayat yang sedang dibacakan (0 = tidak ada).
  final int activeVerse;

  /// Pasal dari ayat aktif, agar ayat bernomor sama di pasal lain tidak ikut.
  final int activeChapter;

  /// Gulir otomatis mengikuti ayat aktif.
  final bool followAudio;

  /// Dipanggil saat pengguna menggulir manual (untuk berhenti mengikuti).
  final void Function(bool follow)? onFollowAudio;

  /// Faktor zoom teks ayat (1.0 = 100%).
  final double textScale;

  final ScrollPhysics? physics;

  @override
  State<VerseList> createState() => _VerseListState();
}

/// Judul perikop; ditampilkan di awal perikop, termasuk di tengah pasal.
class _Pericope {
  const _Pericope(this.title);

  final String title;
}

class _VerseListState extends State<VerseList> {
  final _keys = <int, GlobalKey>{};

  int _handledToken = 0;
  String? _visibleChapterKey;
  bool _requestingMore = false;
  int _lastActiveVerse = 0;
  int _lastActiveChapter = 0;
  bool _wasFollowing = true;

  /// Saat fokus diminta, semua baris dibangun dulu supaya baris tujuan punya
  /// context dan bisa digulir tepat ke atas (ListView normal hanya membangun
  /// baris yang terlihat). Nilainya harus berhingga; `double.infinity` membuat
  /// geometri semantics tidak valid.
  bool _revealPending = false;

  /// Cukup untuk pasal terpanjang (Mazmur 119: 176 ayat).
  static const double _buildAllExtent = 100000;

  @override
  void initState() {
    super.initState();
    if (widget.focusVerse > 0) {
      _handledToken = widget.focusToken;
      _revealPending = true;
      _scheduleReveal();
    }
  }

  @override
  void didUpdateWidget(VerseList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verses.isEmpty ||
        widget.verses.isEmpty ||
        oldWidget.verses.first.id != widget.verses.first.id) {
      _visibleChapterKey = null;
    }
    if (widget.focusToken != _handledToken && widget.focusVerse > 0) {
      _handledToken = widget.focusToken;
      _revealPending = true;
      _scheduleReveal();
    }

    final activeChanged =
        widget.activeVerse != _lastActiveVerse ||
        widget.activeChapter != _lastActiveChapter;
    final followChanged = widget.followAudio && !_wasFollowing;
    _wasFollowing = widget.followAudio;
    if (widget.followAudio && (activeChanged || followChanged)) {
      _lastActiveVerse = widget.activeVerse;
      _lastActiveChapter = widget.activeChapter;
      _scheduleActiveReveal();
    } else if (!widget.followAudio) {
      _lastActiveVerse = widget.activeVerse;
      _lastActiveChapter = widget.activeChapter;
    }
  }

  void _scheduleReveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final focusId = widget.verses
          .where((v) => v.verse == widget.focusVerse)
          .map((v) => v.id)
          .firstOrNull;
      final target = focusId == null ? null : _keys[focusId]?.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          alignment: 0,
          duration: _scrollDurationFor(target),
          curve: Curves.easeInOutCubic,
        );
      }
      if (mounted) setState(() => _revealPending = false);
    });
  }

  /// Jarak jauh (mis. ayat 100) diberi durasi lebih panjang supaya gulirannya
  /// tidak terasa melompat, tapi tetap dibatasi agar tidak lambat.
  Duration _scrollDurationFor(BuildContext target) {
    final box = target.findRenderObject();
    final position = Scrollable.maybeOf(target)?.position;
    if (box is! RenderBox || position == null || !position.hasPixels) {
      return const Duration(milliseconds: 300);
    }
    final destination = RenderAbstractViewport.of(
      box,
    ).getOffsetToReveal(box, 0).offset;
    final distance = (destination - position.pixels).abs();
    final ms = (250 + distance / 8).clamp(250, 700).round();
    return Duration(milliseconds: ms);
  }

  void _scheduleActiveReveal() {
    if (widget.activeVerse <= 0) return;
    // Bangun semua baris dulu: ayat aktif bisa berada jauh di luar viewport
    // sehingga belum punya context dan tidak bisa digulir ke sana.
    _revealPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.followAudio) {
        final id = widget.verses
            .where(
              (v) =>
                  v.verse == widget.activeVerse &&
                  v.chapter == widget.activeChapter,
            )
            .map((v) => v.id)
            .firstOrNull;
        final target = id == null ? null : _keys[id]?.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(
            target,
            alignment: 0.35,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      }
      setState(() => _revealPending = false);
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      widget.onFollowAudio?.call(false);
    }
    _reportVisibleChapter();
    if (widget.hasMore && notification.metrics.extentAfter < 320) {
      _requestMore();
    }
    return false;
  }

  /// Pasal dari ayat yang berada di puncak layar. Memakai baris ayat, bukan
  /// penanda pasal, karena baris di area terlihat selalu ter-mount sedangkan
  /// penanda bisa sudah dilepas dari pohon widget.
  void _reportVisibleChapter() {
    int? bookId;
    int? chapter;
    int? fallbackBook;
    int? fallbackChapter;
    for (final verse in widget.verses) {
      final element = _keys[verse.id]?.currentContext;
      if (element == null) continue;
      final box = element.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      if (box.localToGlobal(Offset.zero).dy <= 80) {
        bookId = verse.bookId;
        chapter = verse.chapter;
        continue;
      }
      // Baris pertama di bawah garis atas: dipakai kalau tidak ada yang di atas.
      fallbackBook ??= verse.bookId;
      fallbackChapter ??= verse.chapter;
      break;
    }
    bookId ??= fallbackBook;
    chapter ??= fallbackChapter;
    if (bookId == null || chapter == null) return;
    final key = '$bookId:$chapter';
    if (key == _visibleChapterKey) return;
    _visibleChapterKey = key;
    widget.onChapterVisible?.call(bookId, chapter);
  }

  Future<void> _requestMore() async {
    if (_requestingMore) return;
    _requestingMore = true;
    try {
      widget.onLoadMore?.call();
    } finally {
      _requestingMore = false;
    }
  }

  List<Object> _buildItems() {
    final items = <Object>[];
    String? previous;
    for (final verse in widget.verses) {
      if (verse.pericope != null && verse.pericope != previous) {
        items.add(_Pericope(verse.pericope!));
      }
      previous = verse.pericope;
      items.add(verse);
    }
    return items;
  }

  /// Rata tengah, ikut zoom teks, dan membungkus ke baris baru — tidak boleh
  /// dipotong. Kapitalisasi mengikuti data perikop (EYD), bukan tiap kata.
  Widget _heading(BuildContext context, String title) {
    return Container(
      color: AppTokens.surfaceOf(context),
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space16,
        AppTokens.space16,
        AppTokens.space8,
      ),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: AppText.pericope.copyWith(
          fontSize: AppTokens.fs17 * widget.textScale,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _buildItems();
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ListView.builder(
        padding: EdgeInsets.zero,
        physics: widget.physics,
        cacheExtent: _revealPending ? _buildAllExtent : null,
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == items.length) return _footer(context);
          final item = items[i];
          if (item is _Pericope) return _heading(context, item.title);
          final v = item as db.VerseRow;
          final color = widget.highlightColorOf(v.id);
          return VerseRow(
            key: _keys.putIfAbsent(v.id, GlobalKey.new),
            number: v.verse,
            text: v.verseText,
            textScale: widget.textScale,
            highlighted: color != null,
            highlightColor: color,
            bookmarked: widget.bookmarkedVerseIds.contains(v.id),
            selected: widget.isSelected(v),
            active:
                v.verse == widget.activeVerse &&
                v.chapter == widget.activeChapter,
            onTap: () => widget.onTapVerse(v),
            onLongPress: widget.onLongPressVerse == null
                ? null
                : () => widget.onLongPressVerse!(v),
          );
        },
      ),
    );
  }

  Widget _footer(BuildContext context) {
    if (widget.onLoadMore == null) return const SizedBox.shrink();
    if (widget.hasMore) {
      return InkWell(
        key: const Key('load-next-chapter'),
        onTap: _requestMore,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space16,
            vertical: AppTokens.space20,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Pasal berikutnya',
                style: AppText.meta11.copyWith(color: AppTokens.primary),
              ),
              const SizedBox(width: AppTokens.space6),
              const Icon(
                Icons.arrow_downward,
                size: 14,
                color: AppTokens.primary,
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space16,
        vertical: AppTokens.space20,
      ),
      child: Text(
        'Akhir Alkitab',
        textAlign: TextAlign.center,
        style: AppText.meta11,
      ),
    );
  }
}
