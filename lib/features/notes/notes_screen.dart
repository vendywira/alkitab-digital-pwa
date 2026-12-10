import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes/app_shell.dart' show tabSwipeEdge;
import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/content_db.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/collection_cards.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/kit.dart';
import '../reader/highlight_store.dart';
import 'export_sheet.dart';
import 'import_sheet.dart';
import 'note_reference.dart';
import 'manage_tags_sheet.dart';

/// Tab Koleksi: Catatan / Bookmark / Sorotan (mockup 7, 8, 13, 14, 19, 18).
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  final controller = TextEditingController();
  String query = '';
  Set<int>? _noteFtsIds;
  int? tagFilter;
  String? colorFilter;
  int tab = 0;

  /// Geser horizontal di area daftar untuk pindah sub-tab.
  double _dragDx = 0;
  bool _ignoreDrag = false;

  static const _titles = ['Catatan Saya', 'Bookmark', 'Sorotan'];
  static const _hints = [
    'Cari catatan & tag',
    'Cari bookmark & tag',
    'Cari sorotan atau ayat',
  ];
  static const _colors = [
    (name: 'yellow', label: 'Kuning'),
    (name: 'green', label: 'Hijau'),
    (name: 'blue', label: 'Biru'),
    (name: 'pink', label: 'Merah muda'),
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _refreshNoteFts(String q) async {
    final trimmed = q.trim();
    if (trimmed.isEmpty) {
      if (mounted) setState(() => _noteFtsIds = null);
      return;
    }
    final scope = AppScope.of(context);
    final ids = await scope.highlights.db.searchNotes(trimmed);
    if (mounted && query.trim() == trimmed) {
      setState(() => _noteFtsIds = ids.isEmpty ? null : ids.toSet());
    }
  }

  void _selectTab(int i) {
    if (i < 0 || i >= _titles.length || i == tab) return;
    // Pilihan tidak boleh ikut pindah tab: aksi bar bawah hanya berlaku untuk
    // tab yang sedang tampil.
    AppScope.of(context).highlights.clearSelection();
    setState(() {
      tab = i;
      query = '';
      _noteFtsIds = null;
      controller.clear();
      tagFilter = null;
      colorFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final store = scope.highlights;

    return Scaffold(
      appBar: AppTopBar(
        title: _titles[tab],
        actions: [
          Observer(
            builder: (_) {
              if (!store.hasSelection) {
                return tab == 0
                    ? _BarChip(
                        label: 'Impor',
                        filled: false,
                        onTap: () => showImportSheet(context),
                      )
                    : const SizedBox.shrink();
              }
              final ids = _visibleIds(store);
              final allSelected =
                  ids.isNotEmpty && ids.every((id) => _isSelected(store, id));
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _BarChip(
                    label: allSelected ? 'Batal semua' : 'Tandai semua',
                    filled: allSelected,
                    onTap: () {
                      if (allSelected) {
                        store.clearSelection();
                        return;
                      }
                      switch (tab) {
                        case 0:
                          store.selectAllNotes(ids);
                        case 1:
                          store.selectAllBookmarks(ids);
                        default:
                          store.selectAllHighlights(ids);
                      }
                    },
                  ),
                  const SizedBox(width: AppTokens.space6),
                  _BarChip(
                    label: 'Batal',
                    filled: false,
                    onTap: store.clearSelection,
                  ),
                ],
              );
            },
          ),
        ],
      ),
      floatingActionButton: Observer(
        // Baca hasSelection lebih dulu agar Observer tetap punya dependensi
        // walau sedang di tab Bookmark/Sorotan.
        builder: (_) => !store.hasSelection && tab == 0
            ? FloatingActionButton(
                key: const Key('add-note-fab'),
                onPressed: () => context.push('/catatan/baru'),
                child: const Icon(Icons.add),
              )
            : const SizedBox.shrink(),
      ),
      body: Observer(
        builder: (_) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.space16,
                    AppTokens.space16,
                    AppTokens.space16,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ModeTabs(
                        labels: const ['Catatan', 'Bookmark', 'Sorotan'],
                        index: tab,
                        onChanged: _selectTab,
                      ),
                      const SizedBox(height: AppTokens.space12),
                      SearchField(
                        controller: controller,
                        hint: _hints[tab],
                        onChanged: (v) {
                          setState(() => query = v);
                          _refreshNoteFts(v);
                        },
                      ),
                      if (!store.hasSelection) ...[
                        const SizedBox(height: AppTokens.space10),
                        Text(
                          'Tekan lama kartu untuk memilih',
                          style: AppText.meta10.copyWith(
                            fontSize: AppTokens.fs10,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppTokens.space12),
                      SizedBox(
                        height: AppTokens.pillHeight,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            FilterPill(
                              label: 'Semua',
                              selected: tab == 2
                                  ? colorFilter == null && tagFilter == null
                                  : tagFilter == null,
                              onTap: () => setState(() {
                                tagFilter = null;
                                colorFilter = null;
                              }),
                            ),
                            const SizedBox(width: AppTokens.space8),
                            if (tab == 2) ...[
                              for (final c in _colors) ...[
                                FilterPill(
                                  label: c.label,
                                  selected: colorFilter == c.name,
                                  onTap: () => setState(
                                    () => colorFilter = colorFilter == c.name
                                        ? null
                                        : c.name,
                                  ),
                                ),
                                const SizedBox(width: AppTokens.space8),
                              ],
                            ],
                            for (final t in store.usedTags) ...[
                              FilterPill(
                                label: t.name,
                                selected: tagFilter == t.id,
                                onTap: () => setState(
                                  () => tagFilter = tagFilter == t.id
                                      ? null
                                      : t.id,
                                ),
                              ),
                              const SizedBox(width: AppTokens.space8),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.space12),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: (d) {
                            final width = MediaQuery.sizeOf(context).width;
                            _ignoreDrag =
                                d.globalPosition.dx < tabSwipeEdge ||
                                d.globalPosition.dx > width - tabSwipeEdge;
                            _dragDx = 0;
                          },
                          onHorizontalDragUpdate: (d) {
                            if (!_ignoreDrag) _dragDx += d.delta.dx;
                          },
                          onHorizontalDragEnd: (_) {
                            if (_ignoreDrag || _dragDx.abs() < 60) return;
                            _selectTab(_dragDx < 0 ? tab + 1 : tab - 1);
                          },
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            // Tumpuk isi lama & baru selebar area daftar agar
                            // tidak ada lompatan ukuran saat transisi.
                            layoutBuilder: (currentChild, previousChildren) =>
                                Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ...previousChildren,
                                    if (currentChild != null) currentChild,
                                  ],
                                ),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: Tween<double>(
                                      begin: 0.985,
                                      end: 1,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                ),
                            child: KeyedSubtree(
                              key: ValueKey<int>(tab),
                              child: switch (tab) {
                                0 => _notes(),
                                1 => _bookmarks(),
                                _ => _highlights(),
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (store.hasSelection) _SelectionBar(store: store, tab: tab),
            ],
          );
        },
      ),
    );
  }

  /// Catatan yang lolos pencarian & filter tag saat ini.
  List<NoteRow> _visibleNotes(HighlightStore store) {
    final q = query.toLowerCase();
    String refTextOf(NoteRow n) => (store.referencesByNote[n.id] ?? const [])
        .map((r) => referenceLabelOf(r, store.verseLabels))
        .join(' ')
        .toLowerCase();
    return store.notes.where((n) {
      final ftsIds = _noteFtsIds;
    final matchesQuery =
        q.isEmpty ||
        (ftsIds != null && ftsIds.contains(n.id)) ||
        refTextOf(n).contains(q) ||
        (ftsIds == null &&
            (n.body.toLowerCase().contains(q) ||
                n.title.toLowerCase().contains(q)));
      final matchesTag =
          tagFilter == null ||
          (store.tagsByNote[n.id] ?? const []).any((t) => t.id == tagFilter);
      return matchesQuery && matchesTag;
    }).toList();
  }

  List<BookmarkRow> _visibleBookmarks(HighlightStore store) {
    final q = query.toLowerCase();
    return store.bookmarks.where((b) {
      final label = (store.verseLabels[b.verseId] ?? '').toLowerCase();
      final tags = store.tagsByVerse[b.verseId] ?? const [];
      final matchesQuery = q.isEmpty || label.contains(q);
      final matchesTag =
          tagFilter == null || tags.any((t) => t.id == tagFilter);
      return matchesQuery && matchesTag;
    }).toList();
  }

  List<HighlightRow> _visibleHighlights(HighlightStore store) =>
      store.highlights.where((h) {
        final tags = store.tagsForHighlight(h);
        return (colorFilter == null || h.color == colorFilter) &&
            (tagFilter == null || tags.any((t) => t.id == tagFilter));
      }).toList();

  /// Id entri yang bisa dipilih di tab aktif (mengikuti pencarian & filter).
  List<int> _visibleIds(HighlightStore store) => switch (tab) {
    0 => [for (final n in _visibleNotes(store)) n.id],
    1 => [for (final b in _visibleBookmarks(store)) b.verseId],
    _ => [for (final h in _visibleHighlights(store)) h.verseId],
  };

  bool _isSelected(HighlightStore store, int id) => switch (tab) {
    0 => store.selectedNoteIds.contains(id),
    1 => store.selectedBookmarkIds.contains(id),
    _ => store.selectedHighlightIds.contains(id),
  };

  Widget _notes() {
    final scope = AppScope.of(context);
    final store = scope.highlights;
    final notes = _visibleNotes(store);

    if (notes.isEmpty) {
      return const EmptyState(
        icon: Icons.edit_note,
        title: 'Belum ada catatan',
        message: 'Tekan lama kartu untuk memilih.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: AppTokens.space16),
      itemCount: notes.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppTokens.space12),
      itemBuilder: (context, i) {
        final note = notes[i];
        final refs = store.referencesByNote[note.id] ?? const [];
        // Item list dibangun lazy, jadi pembacaan seleksi harus punya
        // Observer sendiri agar centang kartu ikut berubah.
        return Observer(
          builder: (_) => NoteCard(
            note: note,
            title: noteDisplayTitle(note, refs, store.verseLabels),
            reference: refs.isEmpty
                ? ''
                : referenceLabelOf(refs.first, store.verseLabels),
            referenceCount: refs.length,
            tags: store.tagsByNote[note.id] ?? const [],
            attachments: store.attachmentsByNote[note.id] ?? const [],
            selected: store.selectedNoteIds.contains(note.id),
            selectionMode: store.selectedNoteIds.isNotEmpty,
            onTap: () {
              if (store.selectedNoteIds.isNotEmpty) {
                store.toggleSelect(note.id);
              } else {
                context.push('/catatan/${note.id}');
              }
            },
            onLongPress: () => store.toggleSelect(note.id),
            onTagTap: () => showManageTagsSheet(context, noteIds: [note.id]),
          ),
        );
      },
    );
  }

  Widget _bookmarks() {
    final scope = AppScope.of(context);
    final store = scope.highlights;
    final items = _visibleBookmarks(store);

    if (items.isEmpty) {
      return const EmptyState(
        icon: Icons.bookmark_border,
        title: 'Belum ada bookmark',
        message: 'Tandai ayat dari layar Baca.',
      );
    }
    final ids = items.map((b) => b.verseId).toSet();
    return FutureBuilder<Map<int, VerseRow>>(
      future: scope.bible.db.versesByIds(ids).then(
        (rows) => {for (final r in rows) r.id: r},
      ),
      builder: (context, snap) {
        final verses = snap.data ?? const <int, VerseRow>{};
        return ListView.separated(
          padding: const EdgeInsets.only(bottom: AppTokens.space16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppTokens.space12),
          itemBuilder: (context, i) {
            final b = items[i];
            final endVerseId = b.refEndVerseId ?? b.verseId;
            return Observer(
              builder: (_) {
                final selectionMode = store.selectedBookmarkIds.isNotEmpty;
                return BookmarkCard(
                  verseId: b.verseId,
                  reference: store.verseLabels[b.verseId] ?? 'Ayat',
                  endReference: b.refEndVerseId == null
                      ? null
                      : store.verseLabels[b.refEndVerseId],
                  content: scope.bible.db,
                  verse: verses[b.verseId],
                  tags: store.tagsByVerse[b.verseId] ?? const [],
                  highlightQuery: query.startsWith('"') ? '' : query,
                  selected: store.selectedBookmarkIds.contains(b.verseId),
                  selectionMode: selectionMode,
                  onLongPress: () => store.toggleBookmarkSelect(b.verseId),
                  onTagTap: () =>
                      showManageTagsSheet(context, verseIds: [b.verseId]),
                  onTap: () async {
                    if (selectionMode) {
                      store.toggleBookmarkSelect(b.verseId);
                      return;
                    }
                    final bookId = b.verseId ~/ 1000000;
                    final chapter = (b.verseId % 1000000) ~/ 1000;
                    await scope.bible.openVerse(bookId, chapter, b.verseId % 1000);
                    scope.bible.rangeEnd = endVerseId % 1000;
                    if (context.mounted) context.go('/baca');
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _highlights() {
    final scope = AppScope.of(context);
    final store = scope.highlights;
    final items = _visibleHighlights(store);

    if (items.isEmpty) {
      return const EmptyState(
        icon: Icons.brush_outlined,
        title: 'Belum ada sorotan',
        message: 'Pilih warna dari Aksi Ayat.',
      );
    }
    final ids = items.map((h) => h.verseId).toSet();
    return FutureBuilder<Map<int, VerseRow>>(
      future: scope.bible.db.versesByIds(ids).then(
        (rows) => {for (final r in rows) r.id: r},
      ),
      builder: (context, snap) {
        final verses = snap.data ?? const <int, VerseRow>{};
        return ListView.separated(
          padding: const EdgeInsets.only(bottom: AppTokens.space16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppTokens.space12),
          itemBuilder: (context, i) {
            final h = items[i];
            final endVerseId = h.refEndVerseId ?? h.verseId;
            return Observer(
              builder: (_) {
                final selectionMode = store.selectedHighlightIds.isNotEmpty;
                return HighlightCard(
                  verseId: h.verseId,
                  reference: store.verseLabels[h.verseId] ?? 'Ayat',
                  endReference: h.refEndVerseId == null
                      ? null
                      : store.verseLabels[h.refEndVerseId],
                  content: scope.bible.db,
                  verse: verses[h.verseId],
                  colorName: h.color,
                  date: h.updatedAt,
                  tags: store.tagsForHighlight(h),
                  selected: store.selectedHighlightIds.contains(h.verseId),
                  selectionMode: selectionMode,
                  onLongPress: () => store.toggleHighlightSelect(h.verseId),
                  onTagTap: () =>
                      showManageTagsSheet(context, verseIds: highlightVerseIds(h)),
                  onTap: () async {
                    if (selectionMode) {
                      store.toggleHighlightSelect(h.verseId);
                      return;
                    }
                    final bookId = h.verseId ~/ 1000000;
                    final chapter = (h.verseId % 1000000) ~/ 1000;
                    await scope.bible.openVerse(bookId, chapter, h.verseId % 1000);
                    scope.bible.rangeEnd = endVerseId % 1000;
                    if (context.mounted) context.go('/baca');
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Bar bawah mode pilih: jumlah terpilih + aksi sesuai tab.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({required this.store, required this.tab});

  final HighlightStore store;
  final int tab;

  int get _count => switch (tab) {
    0 => store.selectedNoteIds.length,
    1 => store.selectedBookmarkIds.length,
    _ => store.selectedHighlightIds.length,
  };

  List<int> get _verseIds => tab == 1
      ? store.selectedBookmarkIds.toList()
      : store.selectedHighlightVerseIds;

  Future<void> _delete(BuildContext context) async {
    final count = _count;
    switch (tab) {
      case 0:
        await store.deleteSelected();
      case 1:
        await store.deleteSelectedBookmarks();
      default:
        await store.deleteSelectedHighlights();
    }
    if (!context.mounted) return;
    final label = switch (tab) {
      0 => '$count catatan dihapus',
      1 => '$count bookmark dihapus',
      _ => '$count sorotan dihapus',
    };
    final undo = switch (tab) {
      0 => store.undoDelete,
      1 => store.undoDeleteBookmarks,
      _ => store.undoDeleteHighlights,
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          label,
          style: AppText.navLabel.copyWith(color: Colors.white),
        ),
        action: SnackBarAction(
          label: 'Urungkan',
          textColor: AppTokens.accent,
          onPressed: undo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Hitungan & aksi bergantung pada seleksi, jadi harus ikut ter-observe.
    return Observer(
      builder: (_) => Container(
        height: AppTokens.navHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
        decoration: BoxDecoration(
          color: AppTokens.surfaceOf(context),
          border: Border(top: BorderSide(color: AppTokens.borderOf(context))),
        ),
        child: Row(
          children: [
            Text(
              '$_count dipilih',
              style: AppText.cardRef.copyWith(fontSize: AppTokens.fs12),
            ),
            const Spacer(),
            if (tab == 0) ...[
              _SmallButton(
                label: 'Ekspor',
                filled: true,
                onTap: () =>
                    showExportSheet(context, store.selectedNoteIds.toList()),
              ),
              const SizedBox(width: AppTokens.space6),
            ],
            _SmallButton(
              label: 'Tag',
              filled: false,
              onTap: () => tab == 0
                  ? showManageTagsSheet(
                      context,
                      noteIds: store.selectedNoteIds.toList(),
                    )
                  : showManageTagsSheet(context, verseIds: _verseIds),
            ),
            const SizedBox(width: AppTokens.space6),
            _SmallButton(
              label: 'Hapus',
              danger: true,
              onTap: () => _delete(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.onTap,
    this.filled = false,
    this.danger = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final bg = danger
        ? AppTokens.dangerSoft
        : filled
        ? AppTokens.primary
        : AppTokens.surfaceOf(context);
    final fg = danger
        ? AppTokens.danger
        : filled
        ? Colors.white
        : AppTokens.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTokens.radius10),
          border: filled || danger
              ? null
              : Border.all(color: AppTokens.primary),
        ),
        child: Text(label, style: AppText.buttonSm.copyWith(color: fg)),
      ),
    );
  }
}

/// Chip kecil di app bar (Impor / Batal).
class _BarChip extends StatelessWidget {
  const _BarChip({
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: AppTokens.pillHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: filled ? AppTokens.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          border: filled
              ? null
              : Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: Text(
          label,
          style: AppText.buttonSm.copyWith(
            color: filled ? AppTokens.primary : Colors.white,
            fontSize: AppTokens.fs12,
          ),
        ),
      ),
    );
  }
}
