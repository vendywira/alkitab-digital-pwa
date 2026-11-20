import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart' as db;
import '../../shared/widgets/verse_row.dart';

/// Daftar ayat satu pasal, judul perikop ikut menggulir di atasnya.
class VerseList extends StatefulWidget {
  const VerseList({
    required this.pericope,
    required this.verses,
    required this.highlightColorOf,
    required this.isSelected,
    required this.onTapVerse,
    this.onLongPressVerse,
    this.focusVerse = 0,
    this.focusToken = 0,
    this.textScale = 1.0,
    this.physics,
    super.key,
  });

  final String pericope;
  final List<db.VerseRow> verses;
  final Color? Function(int verseId) highlightColorOf;
  final bool Function(dynamic verse) isSelected;
  final void Function(db.VerseRow verse) onTapVerse;

  /// Tekan lama untuk mulai memilih rentang ayat.
  final void Function(db.VerseRow verse)? onLongPressVerse;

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

class _VerseListState extends State<VerseList> {
  final _keys = <int, GlobalKey>{};
  int _handledToken = 0;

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
    if (widget.focusToken != _handledToken && widget.focusVerse > 0) {
      _handledToken = widget.focusToken;
      _revealPending = true;
      _scheduleReveal();
    }
  }

  void _scheduleReveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _keys[widget.focusVerse]?.currentContext;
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

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: EdgeInsets.zero,
      physics: widget.physics,
      cacheExtent: _revealPending ? _buildAllExtent : null,
      itemCount: widget.verses.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Container(
            color: AppTokens.surfaceOf(context),
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space16,
              AppTokens.space16,
              AppTokens.space16,
              AppTokens.space8,
            ),
            child: Text(widget.pericope, style: AppText.pericope),
          );
        }
        final v = widget.verses[i - 1];
        final color = widget.highlightColorOf(v.id);
        return VerseRow(
          key: _keys.putIfAbsent(v.verse, GlobalKey.new),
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
    );
  }
}
