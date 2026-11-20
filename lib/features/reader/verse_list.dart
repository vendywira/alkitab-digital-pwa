import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart' as db;
import '../../shared/widgets/verse_row.dart';

/// Daftar ayat yang bisa berlanjut ke pasal/kitab berikutnya saat digulir.
class VerseList extends StatefulWidget {
  const VerseList({
    required this.pericope,
    required this.verses,
    required this.highlightColorOf,
    required this.isSelected,
    required this.onTapVerse,
    this.onLongPressVerse,
    this.chapterTitleOf,
    this.onChapterVisible,
    this.onLoadMore,
    this.hasMore = false,
    this.focusVerse = 0,
    this.focusToken = 0,
    this.textScale = 1.0,
    this.physics,
    super.key,
  });

  final String pericope;
  final List<db.VerseRow> verses;
  final Color? Function(int verseId) highlightColorOf;
  final bool Function(db.VerseRow verse) isSelected;
  final void Function(db.VerseRow verse) onTapVerse;

  /// Tekan lama untuk mulai memilih rentang ayat.
  final void Function(db.VerseRow verse)? onLongPressVerse;

  /// Judul untuk pasal lanjutan, mis. "Kejadian 2".
  final String Function(db.VerseRow verse)? chapterTitleOf;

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

  /// Faktor zoom teks ayat (1.0 = 100%).
  final double textScale;

  final ScrollPhysics? physics;

  @override
  State<VerseList> createState() => _VerseListState();
}

class _Section {
  const _Section(this.bookId, this.chapter, this.title);

  final int bookId;
  final int chapter;
  final String title;

  String get key => '$bookId:$chapter';
}

/// Judul perikop di tengah pasal (mis. Mat 5:13).
class _Pericope {
  const _Pericope(this.title);

  final String title;
}

class _VerseListState extends State<VerseList> {  final _keys = <int, GlobalKey>{};

  final _chapterKeys = <String, GlobalKey>{};
  int _handledToken = 0;
  String? _visibleChapterKey;
  bool _requestingMore = false;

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
      _chapterKeys.clear();
    }
    if (widget.focusToken != _handledToken && widget.focusVerse > 0) {
      _handledToken = widget.focusToken;
      _revealPending = true;
      _scheduleReveal();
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

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    _reportVisibleChapter();
    if (widget.hasMore && notification.metrics.extentAfter < 320) {
      _requestMore();
    }
    return false;
  }

  /// Pasal yang judulnya sudah melewati bagian atas daftar. Judul pasal
  /// sebelumnya bisa sudah tidak dibangun lagi, jadi hasil terakhir disimpan.
  void _reportVisibleChapter() {
    String? found;
    for (final entry in _chapterKeys.entries) {
      final context = entry.value.currentContext;
      if (context == null) continue;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      if (box.localToGlobal(Offset.zero).dy <= 80) found = entry.key;
    }
    if (found == null || found == _visibleChapterKey) return;
    _visibleChapterKey = found;
    final parts = found.split(':');
    widget.onChapterVisible?.call(
      int.parse(parts.first),
      int.parse(parts.last),
    );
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
    int? bookId;
    int? chapter;
    String? previous;
    for (final verse in widget.verses) {
      final newChapter = verse.bookId != bookId || verse.chapter != chapter;
      if (newChapter) {
        bookId = verse.bookId;
        chapter = verse.chapter;
        items.add(
          _Section(
            verse.bookId,
            verse.chapter,
            items.isEmpty
                ? widget.pericope
                : widget.chapterTitleOf?.call(verse) ??
                      'Pasal ${verse.chapter}',
          ),
        );
      }
      // Perikop baru di tengah pasal; ayat 1 pasal pertama sudah jadi judul seksi.
      if (verse.pericope != null &&
          verse.pericope != previous &&
          !(newChapter && items.length == 1)) {
        items.add(_Pericope(verse.pericope!));
      }
      previous = verse.pericope;
      items.add(verse);
    }
    return items;
  }

  Widget _heading(BuildContext context, String title, {Key? key}) {
    return Container(
      key: key,
      color: AppTokens.surfaceOf(context),
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space16,
        AppTokens.space16,
        AppTokens.space8,
      ),
      child: Text(
        title,
        style: AppText.pericope,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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
          if (item is _Section) {
            return _heading(
              context,
              item.title,
              key: _chapterKeys.putIfAbsent(item.key, GlobalKey.new),
            );
          }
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
            selected: widget.isSelected(v),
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
