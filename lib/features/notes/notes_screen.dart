import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/note_card.dart';
import '../../shared/widgets/tag_chip.dart';
import 'export_sheet.dart';
import 'import_sheet.dart';
import 'manage_tags_sheet.dart';

/// Tab Koleksi: Catatan / Bookmark / Sorotan.
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  final controller = TextEditingController();
  String query = '';
  int? tagFilter;
  int tab = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final store = scope.highlights;

    return Scaffold(
      appBar: AppTopBar(
        title: 'Catatan Saya',
        actions: [
          TextButton(
            onPressed: () => showImportSheet(context),
            child: Text(
              'Impor',
              style: AppText.meta.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: Observer(
        builder: (_) {
          final notes = store.notes.where((n) {
            final q = query.toLowerCase();
            final matchesQuery = q.isEmpty || n.body.toLowerCase().contains(q);
            final matchesTag = tagFilter == null ||
                (store.tagsByNote[n.id] ?? const [])
                    .any((t) => t.id == tagFilter);
            return matchesQuery && matchesTag;
          }).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  AppTokens.space12,
                  AppTokens.space16,
                  0,
                ),
                child: TextField(
                  controller: controller,
                  onChanged: (v) => setState(() => query = v),
                  decoration: InputDecoration(
                    hintText: 'Cari catatan',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: AppTokens.primarySoft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (store.usedTags.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space16,
                      vertical: AppTokens.space8,
                    ),
                    children: [
                      for (final t in store.usedTags) ...[
                        TagChip(
                          label: t.name,
                          selected: tagFilter == t.id,
                          onTap: () => setState(
                            () => tagFilter = tagFilter == t.id ? null : t.id,
                          ),
                        ),
                        const SizedBox(width: AppTokens.space6),
                      ],
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space16,
                ),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Catatan')),
                    ButtonSegment(value: 1, label: Text('Bookmark')),
                    ButtonSegment(value: 2, label: Text('Sorotan')),
                  ],
                  selected: {tab},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => tab = v.first),
                ),
              ),
              Expanded(
                child: switch (tab) {
                  0 => _notes(notes),
                  1 => _bookmarks(),
                  _ => _highlights(),
                },
              ),
              if (store.hasSelection)
                Container(
                  color: AppTokens.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space16,
                    vertical: AppTokens.space8,
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${store.selectedNoteIds.length} dipilih',
                        style: AppText.body.copyWith(color: Colors.white),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => showExportSheet(
                          context,
                          store.selectedNoteIds.toList(),
                        ),
                        child: const Text(
                          'Ekspor',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      TextButton(
                        onPressed: () => showManageTagsSheet(
                          context,
                          noteIds: store.selectedNoteIds.toList(),
                        ),
                        child: const Text(
                          'Tag',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _delete(context, store),
                        child: const Text(
                          'Hapus',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _delete(BuildContext context, dynamic store) async {
    final count = store.selectedNoteIds.length;
    await store.deleteSelected();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$count catatan dihapus'),
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: store.undoDelete,
        ),
      ),
    );
  }

  Widget _notes(List<dynamic> notes) {
    if (notes.isEmpty) {
      return const EmptyState(
        icon: Icons.edit_note,
        title: 'Belum ada catatan',
        message: 'Tekan lama kartu untuk memilih.',
      );
    }
    final store = AppScope.of(context).highlights;
    return ListView.builder(
      padding: const EdgeInsets.all(AppTokens.space16),
      itemCount: notes.length,
      itemBuilder: (context, i) {
        final note = notes[i];
        return NoteCard(
          note: note,
          reference: store.verseLabels[note.verseId] ?? 'Catatan',
          tags: store.tagsByNote[note.id] ?? const [],
          selected: store.selectedNoteIds.contains(note.id),
          selectionMode: store.hasSelection,
          onTap: () {
            if (store.hasSelection) {
              store.toggleSelect(note.id);
            } else {
              context.push('/catatan/${note.id}');
            }
          },
          onLongPress: () => store.toggleSelect(note.id),
        );
      },
    );
  }

  Widget _bookmarks() {
    final store = AppScope.of(context).highlights;
    if (store.bookmarks.isEmpty) {
      return const EmptyState(
        icon: Icons.bookmark_border,
        title: 'Belum ada bookmark',
        message: 'Tandai ayat dari layar Baca.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(AppTokens.space16),
      itemCount: store.bookmarks.length,
      itemBuilder: (context, i) {
        final b = store.bookmarks[i];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.bookmark, color: AppTokens.primary),
          title: Text(
            store.verseLabels[b.verseId] ?? 'Ayat',
            style: AppText.body,
          ),
          subtitle: Text(
            'Disimpan ${b.createdAt.day}/${b.createdAt.month}',
            style: AppText.meta,
          ),
          onTap: () => context.go('/baca'),
        );
      },
    );
  }

  Widget _highlights() {
    final store = AppScope.of(context).highlights;
    if (store.highlights.isEmpty) {
      return const EmptyState(
        icon: Icons.brush_outlined,
        title: 'Belum ada sorotan',
        message: 'Pilih warna dari Aksi Ayat.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(AppTokens.space16),
      itemCount: store.highlights.length,
      itemBuilder: (context, i) {
        final h = store.highlights[i];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: switch (h.color) {
                'green' => const Color(0xFFC8E6C9),
                'blue' => const Color(0xFFBBDEFB),
                'pink' => const Color(0xFFF8BBD0),
                _ => AppTokens.highlight,
              },
              shape: BoxShape.circle,
            ),
          ),
          title: Text(
            store.verseLabels[h.verseId] ?? 'Ayat',
            style: AppText.body,
          ),
          onTap: () => context.go('/baca'),
        );
      },
    );
  }
}
