import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_mobx/flutter_mobx.dart' show Observer;
import 'package:mobx/mobx.dart' show ReactionDisposer, reaction;

import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart' as db;
import '../../shared/widgets/verse_row.dart';
import 'verse_audio.dart';

/// Daftar ayat yang bisa berlanjut ke pasal/kitab berikutnya saat digulir.
class VerseList extends StatefulWidget {
  const VerseList({
    required this.verses,
    required this.highlightColorOf,
    this.bookmarkedVerseIds = const {},
    this.isBookmarked,
    required this.isSelected,
    required this.onTapVerse,
    this.onLongPressVerse,
    this.onChapterVisible,
    this.onReadingPosition,
    this.onLoadMore,
    this.onLoadPrevious,
    this.hasMore = false,
    this.focusVerse = 0,
    this.focusChapter = 0,
    this.focusBookId = 0,
    this.focusToken = 0,
    this.activeVerse = 0,
    this.activeChapter = 0,
    this.activeBookId = 0,
    this.activeToken = 0,
    this.followAudio = true,
    this.onFollowAudio,
    this.audio,
    this.textScale = 1.0,
    this.physics,
    super.key,
  });

  final List<db.VerseRow> verses;
  final Color? Function(int verseId) highlightColorOf;

  /// Ayat pertama tiap bookmark; penanda hanya di ayat itu.
  final Set<int> bookmarkedVerseIds;

  /// Sumber status bookmark per baris. Bila diisi, tiap baris membaca status
  /// sendiri sehingga perubahan bookmark tidak membangun ulang layar baca.
  final bool Function(int verseId)? isBookmarked;
  final bool Function(db.VerseRow verse) isSelected;
  final void Function(db.VerseRow verse) onTapVerse;

  /// Tekan lama untuk mulai memilih rentang ayat.
  final void Function(db.VerseRow verse)? onLongPressVerse;

  /// Dipanggil saat guliran masuk ke pasal lain (untuk breadcrumb).
  final void Function(int bookId, int chapter)? onChapterVisible;

  /// Dipanggil saat guliran berhenti atau pasal berganti, membawa ayat teratas
  /// yang masih terlihat (untuk menyimpan posisi baca terakhir).
  final void Function(int bookId, int chapter, int verse)? onReadingPosition;

  /// Dipanggil saat guliran mendekati ayat terakhir.
  final VoidCallback? onLoadMore;

  /// Muat pasal sebelumnya saat pengguna menggulir ke atas; null di awal ALkitab.
  final Future<bool> Function()? onLoadPrevious;

  /// Masih ada pasal setelah yang terakhir dimuat.
  final bool hasMore;

  /// Ayat yang dibawa ke urutan teratas layar (0 = tidak ada).
  final int focusVerse;

  /// Pasal dari ayat fokus; 0 = pasal mana pun yang cocok.
  final int focusChapter;

  /// Kitab dari ayat fokus; 0 = kitab mana pun yang cocok.
  final int focusBookId;

  /// Berubah setiap ada permintaan fokus baru, walau ayatnya sama.
  final int focusToken;

  /// Nomor ayat yang sedang dibacakan (0 = tidak ada).
  final int activeVerse;

  /// Pasal dari ayat aktif, agar ayat bernomor sama di pasal lain tidak ikut.
  final int activeChapter;

  /// Kitab dari ayat aktif, agar pasal bernomor sama di kitab lain tidak ikut.
  final int activeBookId;

  /// Berubah untuk memaksa daftar kembali ke ayat aktif (mis. sheet ditutup).
  final int activeToken;

  /// Gulir otomatis mengikuti ayat aktif.
  final bool followAudio;

  /// Dipanggil saat pengguna menggulir manual (untuk berhenti mengikuti).
  final void Function(bool follow)? onFollowAudio;

  /// Sumber status audio. Bila diisi, daftar membaca status langsung dari
  /// store lewat Observer per baris sehingga pergantian ayat audio tidak
  /// membangun ulang layar/daftar; properti `active*` di atas diabaikan.
  final VerseAudio? audio;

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
  final _controller = ScrollController();
  bool _requestingPrevious = false;

  /// Menahan pembaruan breadcrumb saat daftar bergeser karena prepend.
  bool _suppressChapterReport = false;

  int _handledToken = 0;
  String? _visibleChapterKey;
  bool _requestingMore = false;
  int _lastActiveVerse = 0;
  int _lastActiveChapter = 0;
  int _lastActiveBookId = 0;
  int _lastActiveToken = 0;
  bool _wasFollowing = true;

  /// Mengikuti status audio langsung dari store (mode [VerseList.audio]).
  ReactionDisposer? _audioReaction;

  int get _activeVerse => widget.audio?.activeVerse ?? widget.activeVerse;
  int get _activeChapter => widget.audio?.activeChapter ?? widget.activeChapter;
  int get _activeBookId => widget.audio?.activeBookId ?? widget.activeBookId;
  bool get _followAudio => widget.audio?.followAudio ?? widget.followAudio;

  /// Ayat teratas terakhir yang terlihat; dipakai untuk menyimpan posisi baca.
  (int, int, int)? _visiblePosition;

  /// Tulis posisi ditunda sampai guliran benar-benar tenang.
  Timer? _positionTimer;

  /// Waktu scan terakhir; scan per frame mahal, cukup ~10x per detik.
  int _lastChapterScanMs = 0;

  /// Saat fokus diminta, semua baris dibangun dulu supaya baris tujuan punya
  /// context dan bisa digulir tepat ke atas (ListView normal hanya membangun
  /// baris yang terlihat). Nilainya harus berhingga; `double.infinity` membuat
  /// geometri semantics tidak valid.
  bool _revealPending = false;

  /// True selama proses reveal/fokus berlangsung; posisi baca tidak dilapor
  /// sampai reveal selesai agar laporan awal yang keliru tidak tersimpan.
  bool _revealing = false;

  /// Request reveal terbaru; hasil yang lebih lama diabaikan.
  int _revealId = 0;

  /// Cukup untuk pasal terpanjang (Mazmur 119: 176 ayat).
  static const double _buildAllExtent = 100000;

  @override
  void initState() {
    super.initState();
    final audio = widget.audio;
    if (audio != null) {
      _listenAudio(audio);
    }
    final hasActive =
        _activeVerse > 0 && _activeChapter > 0 && _followAudio;
    if (hasActive) {
      // Kembali dari tab lain saat audio berjalan: kejar ayat aktif, bukan
      // fokus lama dari pencarian.
      _handledToken = widget.focusToken;
      _lastActiveVerse = _activeVerse;
      _lastActiveChapter = _activeChapter;
      _lastActiveBookId = _activeBookId;
      _lastActiveToken = widget.audio?.recenterToken ?? widget.activeToken;
      _revealPending = true;
      _scheduleActiveReveal();
    } else if (widget.focusVerse > 0) {
      _handledToken = widget.focusToken;
      _scheduleReveal();
    }
  }

  /// Pantau perubahan ayat/pasal audio dan gulir ke ayat baru. Mode properti
  /// lama tetap ditangani di [didUpdateWidget] untuk kompatibilitas.
  void _listenAudio(VerseAudio audio) {
    _audioReaction = reaction(
      (_) => (
        audio.activeBookId,
        audio.activeChapter,
        audio.activeVerse,
        audio.recenterToken,
        audio.followAudio,
      ),
      (_) {
        if (audio.followAudio && audio.activeVerse > 0) {
          _scheduleActiveReveal();
        }
      },
    );
  }

  @override
  void dispose() {
    _audioReaction?.call();
    _positionTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(VerseList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.verses.length != widget.verses.length ||
        oldWidget.verses.isEmpty ||
        widget.verses.isEmpty ||
        oldWidget.verses.first.id != widget.verses.first.id) {
      _pruneVerseKeys();
    }
    if (oldWidget.verses.isEmpty ||
        widget.verses.isEmpty ||
        oldWidget.verses.first.id != widget.verses.first.id) {
      _visibleChapterKey = null;
      if (widget.verses.isNotEmpty) _schedulePositionReport();
    }
    if (widget.focusToken != _handledToken && widget.focusVerse > 0) {
      _handledToken = widget.focusToken;
      _scheduleReveal();
    }

    if (!identical(widget.audio, oldWidget.audio)) {
      _audioReaction?.call();
      _audioReaction = null;
      final audio = widget.audio;
      if (audio != null) _listenAudio(audio);
    }
    // Mode store audio: perubahan ayat ditangani reaction, bukan update widget.
    if (widget.audio != null) return;

    final activeChanged =
        widget.activeVerse != _lastActiveVerse ||
        widget.activeChapter != _lastActiveChapter ||
        widget.activeBookId != _lastActiveBookId ||
        widget.activeToken != _lastActiveToken;
    final followChanged = widget.followAudio && !_wasFollowing;
    _wasFollowing = widget.followAudio;
    if (widget.followAudio && (activeChanged || followChanged)) {
      _lastActiveVerse = widget.activeVerse;
      _lastActiveChapter = widget.activeChapter;
      _lastActiveBookId = widget.activeBookId;
      _lastActiveToken = widget.activeToken;
      _scheduleActiveReveal();
    } else if (!widget.followAudio) {
      _lastActiveVerse = widget.activeVerse;
      _lastActiveChapter = widget.activeChapter;
      _lastActiveBookId = widget.activeBookId;
      _lastActiveToken = widget.activeToken;
    }
  }

  /// Buang GlobalKey ayat yang sudah tidak ada di daftar. Tanpa ini, sesi
  /// membaca panjang menumpuk ribuan key dan memperberat memori.
  void _pruneVerseKeys() {
    if (_keys.isEmpty) return;
    final live = {for (final v in widget.verses) v.id};
    _keys.removeWhere((id, _) => !live.contains(id));
  }

  void _scheduleReveal() {
    final id = ++_revealId;
    _revealing = true;
    _positionTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || id != _revealId) return;
      try {
      final focusId = widget.verses
          .where(
            (v) =>
                v.verse == widget.focusVerse &&
                (widget.focusChapter == 0 ||
                    v.chapter == widget.focusChapter) &&
                (widget.focusBookId == 0 || v.bookId == widget.focusBookId),
          )
          .map((v) => v.id)
          .firstOrNull;
      if (focusId == null) return;
      if (_keys[focusId]?.currentContext != null) {
        // Tunggu animasi selesai sebelum cacheExtent dikembalikan; kalau
        // dipendekkan lebih dulu, estimasi maxScrollExtent bisa mengecil dan
        // offset terpotong balik ke atas.
        await _scrollToVerse(focusId, alignment: 0);
      } else {
        // Baris tujuan belum terbangun. Perkirakan posisinya dulu; kalau masih
        // meleset, bangun semua baris seperti cara lama supaya fokus tetap
        // tepat. Ini menghindari membangun seluruh pasal untuk kasus biasa.
        await _revealByEstimate(focusId);
        if (!mounted || id != _revealId) return;
        if (_keys[focusId]?.currentContext == null) {
          setState(() => _revealPending = true);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted || id != _revealId) return;
        }
        await _scrollToVerse(focusId, alignment: 0);
      }
      if (mounted && id == _revealId && _revealPending) {
        setState(() => _revealPending = false);
      }
      } finally {
        if (mounted && id == _revealId) {
          _revealing = false;
          _schedulePositionReport();
        }
      }
    });
  }

  /// Gulir ke satu ayat sesudah context-nya dipastikan terbangun. BuildContext
  /// tidak dibawa melewati await supaya aman dari pohon yang sudah dilepas.
  Future<void> _scrollToVerse(
    int verseId, {
    required double alignment,
    Duration? duration,
    Curve curve = Curves.easeInOutCubic,
  }) async {
    final target = _keys[verseId]?.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(
      target,
      alignment: alignment,
      duration: duration ?? _scrollDurationFor(target),
      curve: curve,
    );
  }

  /// Lompat ke perkiraan posisi ayat fokus, lalu koreksi arah sekali bila
  /// barisnya belum masuk cache. Ini menghindari membangun seluruh pasal hanya
  /// untuk mendapat context ayat tujuan (berat di pasal panjang).
  Future<void> _revealByEstimate(int focusId) async {
    if (!_controller.hasClients) return;
    final itemIndexById = <int, int>{};
    var itemCount = 1; // + footer
    String? previousPericope;
    for (final v in widget.verses) {
      if (v.pericope != null && v.pericope != previousPericope) itemCount++;
      previousPericope = v.pericope;
      itemIndexById[v.id] = itemCount - 1;
      itemCount++;
    }
    final focusIndex = itemIndexById[focusId];
    if (focusIndex == null) return;

    final position = _controller.position;
    final average = position.maxScrollExtent > 0
        ? (position.maxScrollExtent / itemCount).clamp(30.0, 220.0)
        : 80.0;
    var estimate = (focusIndex * average).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );

    for (var attempt = 0; attempt < 2; attempt++) {
      _controller.jumpTo(estimate);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      if (_keys[focusId]?.currentContext != null) return;

      // Cari indeks item yang sudah terbangun untuk mengoreksi arah lompatan.
      var minBuilt = 1 << 30;
      var maxBuilt = -1;
      for (final v in widget.verses) {
        if (_keys[v.id]?.currentContext == null) continue;
        final i = itemIndexById[v.id];
        if (i == null) continue;
        if (i < minBuilt) minBuilt = i;
        if (i > maxBuilt) maxBuilt = i;
      }
      if (maxBuilt < 0) break;
      final nearest = focusIndex < minBuilt ? minBuilt : maxBuilt;
      final delta = focusIndex - nearest;
      if (delta == 0) break;
      estimate = (estimate + delta * average).clamp(
        _controller.position.minScrollExtent,
        _controller.position.maxScrollExtent,
      );
    }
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
    if (_activeVerse <= 0) return;
    final revealId = ++_revealId;
    _revealing = true;
    _positionTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || revealId != _revealId) return;
      try {
      if (!_followAudio) return;
      final id = widget.verses
          .where(
            (v) =>
                v.verse == _activeVerse &&
                v.chapter == _activeChapter &&
                (_activeBookId == 0 || v.bookId == _activeBookId),
          )
          .map((v) => v.id)
          .firstOrNull;
      if (id == null) return;
      if (_keys[id]?.currentContext != null) {
        await _scrollToVerse(
          id,
          alignment: 0.35,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        // Ayat aktif jauh di luar viewport: baru sekarang bangun semua baris
        // agar punya context. Pergantian ayat biasa tidak perlu rebuild penuh.
        setState(() => _revealPending = true);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || revealId != _revealId) return;
        await _scrollToVerse(
          id,
          alignment: 0.35,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      if (mounted && revealId == _revealId && _revealPending) {
        setState(() => _revealPending = false);
      }
      } finally {
        if (mounted && revealId == _revealId) {
          _revealing = false;
          _schedulePositionReport();
        }
      }
    });
  }

  /// Guliran manual menghentikan mode mengikuti audio.
  void _stopFollowing() {
    final audio = widget.audio;
    if (audio != null) {
      audio.setFollowAudio(false);
    } else {
      widget.onFollowAudio?.call(false);
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _stopFollowing();
    }
    _reportVisibleChapterThrottled();
    if (notification is ScrollEndNotification) {
      _reportVisibleChapterThrottled(force: true);
      if (!_revealing) {
        _schedulePositionReport();
      }
    }
    if (widget.onLoadPrevious != null &&
        notification.metrics.extentBefore <= 0 &&
        (notification is OverscrollNotification ||
            (notification is ScrollUpdateNotification &&
                (notification.scrollDelta ?? 0) < 0))) {
      _requestPrevious();
    }
    if (widget.hasMore && notification.metrics.extentAfter < 320) {
      _requestMore();
    }
    return false;
  }

  /// Scan render object tiap frame bikin guliran tersendat; batasi ~10x/detik.
  void _reportVisibleChapterThrottled({bool force = false}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - _lastChapterScanMs < 100) return;
    _lastChapterScanMs = now;
    _reportVisibleChapter();
  }

  /// Pasal dari ayat yang berada di puncak layar. Memakai baris ayat, bukan
  /// penanda pasal, karena baris di area terlihat selalu ter-mount sedangkan
  /// penanda bisa sudah dilepas dari pohon widget.
  void _reportVisibleChapter() {
    if (_suppressChapterReport) return;
    (int, int, int)? above;
    (int, int, int)? below;
    for (final verse in widget.verses) {
      final element = _keys[verse.id]?.currentContext;
      if (element == null) continue;
      final box = element.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      if (box.localToGlobal(Offset.zero).dy <= 80) {
        above = (verse.bookId, verse.chapter, verse.verse);
        continue;
      }
      // Baris pertama di bawah garis atas: dipakai kalau tidak ada yang di atas.
      below = (verse.bookId, verse.chapter, verse.verse);
      break;
    }
    // Ayat teratas yang masih menyentuh layar = posisi baca.
    final position = above ?? below;
    if (position == null) return;
    _visiblePosition = position;
    final (bookId, chapter, _) = position;
    final key = '$bookId:$chapter';
    if (key == _visibleChapterKey) return;
    _visibleChapterKey = key;
    widget.onChapterVisible?.call(bookId, chapter);
  }

  int _positionReportId = 0;

  /// Hitung ulang ayat teratas setelah guliran tenang, lalu simpan posisinya.
  /// Dilaporkan pada frame berikutnya supaya layout sudah mutakhir, tanpa
  /// menahan animasi fling.
  void _schedulePositionReport() {
    final id = ++_positionReportId;
    _positionTimer?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || id != _positionReportId) return;
      _reportVisibleChapter();
      final position = _visiblePosition;
      if (position != null) {
        widget.onReadingPosition?.call(position.$1, position.$2, position.$3);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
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

  /// Ayat teratas yang masih terlihat, dipakai sebagai jangkar posisi.
  int? _topVisibleVerseId() {
    for (final v in widget.verses) {
      final ctx = _keys[v.id]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      if (box.localToGlobal(Offset.zero).dy >= 0) return v.id;
    }
    return null;
  }

  double? _globalTopOf(int? verseId) {
    if (verseId == null) return null;
    final ctx = _keys[verseId]?.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  /// Muat pasal sebelumnya tanpa membuat isi yang sedang dilihat melompat.
  ///
  /// Offset daftar disesuaikan memakai posisi layar ayat jangkar, bukan
  /// `maxScrollExtent` (estimasi ListView bisa berubah saat item ditambah).
  Future<void> _requestPrevious() async {
    if (_requestingPrevious) return;
    final load = widget.onLoadPrevious;
    if (load == null) return;
    _requestingPrevious = true;
    _suppressChapterReport = true;
    try {
      // Bangun semua baris agar ayat jangkar tetap punya context setelah pasal
      // sebelumnya disisipkan di atas (ayat jangkar bisa terdorong jauh keluar
      // jangkauan cacheExtent ListView).
      if (!_revealPending) {
        setState(() => _revealPending = true);
        await WidgetsBinding.instance.endOfFrame;
      }
      final anchorId = _topVisibleVerseId();
      final beforeTop = _globalTopOf(anchorId);
      final added = await load();
      if (!added || !mounted) return;
      await WidgetsBinding.instance.endOfFrame;
      final afterTop = _globalTopOf(anchorId);
      if (_controller.hasClients && beforeTop != null && afterTop != null) {
        final pos = _controller.position;
        pos.jumpTo(
          (pos.pixels + (afterTop - beforeTop)).clamp(
            pos.minScrollExtent,
            pos.maxScrollExtent,
          ),
        );
        await WidgetsBinding.instance.endOfFrame;
      }
    } finally {
      _suppressChapterReport = false;
      if (mounted) {
        _reportVisibleChapter();
        setState(() => _revealPending = false);
      }
      _requestingPrevious = false;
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
        controller: _controller,
        padding: EdgeInsets.zero,
        physics: widget.physics,
        cacheExtent: _revealPending ? _buildAllExtent : null,
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == items.length) return _footer(context);
          final item = items[i];
          if (item is _Pericope) return _heading(context, item.title);
          final v = item as db.VerseRow;
          final key = _keys.putIfAbsent(v.id, GlobalKey.new);
          final audio = widget.audio;
          VerseRow row(bool active) {
            final color = widget.highlightColorOf(v.id);
            return VerseRow(
              key: key,
              number: v.verse,
              text: v.verseText,
              textScale: widget.textScale,
              highlighted: color != null,
              highlightColor: color,
              bookmarked:
                  widget.isBookmarked?.call(v.id) ??
                  widget.bookmarkedVerseIds.contains(v.id),
              selected: widget.isSelected(v),
              active: active,
              onTap: () => widget.onTapVerse(v),
              onLongPress: widget.onLongPressVerse == null
                  ? null
                  : () => widget.onLongPressVerse!(v),
            );
          }

          if (audio == null && widget.isBookmarked == null) {
            return row(
              v.verse == widget.activeVerse &&
              v.chapter == widget.activeChapter &&
              (widget.activeBookId == 0 ||
                  v.bookId == widget.activeBookId),
            );
          }
          // Tiap baris punya Observer sendiri: pergantian ayat audio, dan
          // perubahan sorotan/bookmark, hanya membangun ulang baris yang
          // terlihat, bukan Scaffold/app bar/daftar ayat.
          return Observer(
            builder: (_) => row(
              audio == null
                  ? v.verse == widget.activeVerse &&
                        v.chapter == widget.activeChapter &&
                        (widget.activeBookId == 0 ||
                            v.bookId == widget.activeBookId)
                  : v.verse == audio.activeVerse &&
                        v.chapter == audio.activeChapter &&
                        (audio.activeBookId == 0 ||
                            v.bookId == audio.activeBookId),
            ),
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
