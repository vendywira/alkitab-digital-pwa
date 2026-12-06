# Tag untuk Bookmark & Sorotan Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tag bisa diterapkan/dibuat dari kartu catatan, bookmark, dan sorotan di tab Koleksi, dan bookmark/sorotan di ayat yang sama berbagi tag per ayat.

**Architecture:** Tabel baru `VerseTags(verseId, tagId)` di user DB, peta `tagsByVerse` di `HighlightStore`, sheet Kelola Tag diperluas menerima `verseIds`, dan kartu koleksi mendapat chip `+ Tag`.

**Tech Stack:** Flutter, MobX, Drift, build_runner.

---

### Task 1: Data layer tag ayat

**Files:**
- Modify: `lib/core/db/user_db.dart`
- Modify: `lib/features/reader/highlight_store.dart`
- Test: `test/highlight_store_test.dart`

- [ ] **Step 1: Write the failing tests** (tambahkan di dalam `main()` `test/highlight_store_test.dart`)

```dart
  test('tag ayat tersimpan dan terbaca', () async {
    final id = await store.createTag('iman');
    await store.setVerseTags(1001003, [id]);

    expect(store.tagsByVerse[1001003]!.map((t) => t.name), ['iman']);
    expect(store.usedTags.map((t) => t.name), contains('iman'));
  });

  test('tag ayat hilang saat bookmark dan sorotan dihapus', () async {
    final id = await store.createTag('iman');
    await user.toggleBookmark(1001003);
    await user.setHighlight(1001003, 'yellow');
    await store.setVerseTags(1001003, [id]);

    await user.toggleBookmark(1001003);
    await store.load();
    expect(store.tagsByVerse[1001003], isNotEmpty);

    await user.clearHighlight(1001003);
    await store.load();
    expect(store.tagsByVerse.containsKey(1001003), isFalse);
  });
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/highlight_store_test.dart`
Expected: compile error, `setVerseTags`/`tagsByVerse` belum ada.

- [ ] **Step 3: Implement DB table, version, migration**

Di `lib/core/db/user_db.dart`, setelah kelas `NoteTags`:

```dart
class VerseTags extends Table {
  IntColumn get verseId => integer()();
  IntColumn get tagId => integer()();

  @override
  Set<Column> get primaryKey => {verseId, tagId};
}
```

`schemaVersion` 7 → 8 dan tambah cabang migrasi:

```dart
      if (from < 8) {
        await m.createTable(verseTags);
      }
```

- [ ] **Step 4: Implement DB helpers + cleanup**

Di `UserDb` setelah `tagsByNote()`:

```dart
  Future<Map<int, List<TagRow>>> tagsByVerse() async {
    final rows = await select(verseTags).get();
    final all = await allTags();
    final byId = {for (final t in all) t.id: t};
    final out = <int, List<TagRow>>{};
    for (final r in rows) {
      final t = byId[r.tagId];
      if (t != null) out.putIfAbsent(r.verseId, () => []).add(t);
    }
    return out;
  }

  Future<void> setVerseTagLinks(int verseId, List<int> tagIds) =>
      transaction(() async {
        await (delete(
          verseTags,
        )..where((v) => v.verseId.equals(verseId))).go();
        for (final tagId in tagIds) {
          await into(
            verseTags,
          ).insert(VerseTagsCompanion.insert(verseId: verseId, tagId: tagId));
        }
      });
```

Ganti `clearHighlight` menjadi:

```dart
  Future<void> clearHighlight(int verseId) async {
    await (delete(highlights)..where((h) => h.verseId.equals(verseId))).go();
    await _deleteOrphanVerseTags(verseId);
  }

  /// Tag ayat ikut hilang saat tidak ada lagi bookmark/sorotan di ayat itu.
  Future<void> _deleteOrphanVerseTags(int verseId) async {
    final bookmark = await (select(
      bookmarks,
    )..where((b) => b.verseId.equals(verseId))).getSingleOrNull();
    final highlight = await (select(
      highlights,
    )..where((h) => h.verseId.equals(verseId))).getSingleOrNull();
    if (bookmark == null && highlight == null) {
      await (delete(verseTags)..where((v) => v.verseId.equals(verseId))).go();
    }
  }
```

Di `toggleBookmark`, pada cabang hapus (setelah delete bookmark) tambahkan:

```dart
      await _deleteOrphanVerseTags(verseId);
      return false;
```

- [ ] **Step 5: Implement store map + actions**

Di `HighlightStore` setelah `tagsByNote`:

```dart
  final ObservableMap<int, List<TagRow>> tagsByVerse =
      ObservableMap<int, List<TagRow>>();
```

Di `load()`, setelah `tagsByNote` diisi:

```dart
      tagsByVerse
        ..clear()
        ..addAll(await db.tagsByVerse());
```

Ganti isi computed `_usedTags` agar memindai kedua peta:

```dart
    for (final map in [tagsByNote, tagsByVerse]) {
      for (final list in map.values) {
        for (final t in list) {
          if (seen.add(t.id)) out.add(t);
        }
      }
    }
```

Tambahkan action setelah `setTag`:

```dart
  @action
  Future<void> setVerseTags(int verseId, List<int> tagIds) async {
    await db.setVerseTagLinks(verseId, tagIds);
    await load();
  }
```

- [ ] **Step 6: Regenerate Drift code**

Run: `dart run build_runner build --delete-conflicting-outputs`
Expected: `lib/core/db/user_db.g.dart` berisi `VerseTags`/`VerseTagsCompanion`.

- [ ] **Step 7: Run tests and verify they pass**

Run: `flutter test test/highlight_store_test.dart`
Expected: semua test lulus.

- [ ] **Step 8: Commit**

```bash
git add lib/core/db/user_db.dart lib/core/db/user_db.g.dart lib/features/reader/highlight_store.dart test/highlight_store_test.dart
git commit -m "feat: verse-level tags with cleanup on bookmark/highlight removal"
```

---

### Task 2: Sheet Kelola Tag mendukung ayat + chip di kartu koleksi

**Files:**
- Modify: `lib/features/notes/manage_tags_sheet.dart`
- Modify: `lib/shared/widgets/collection_cards.dart`
- Modify: `lib/features/notes/notes_screen.dart`
- Modify: `lib/features/search/search_screen.dart`
- Test: `test/notes_flow_test.dart`

- [ ] **Step 1: Write the failing widget tests** (tambahkan sebelum penutup `main()` di `test/notes_flow_test.dart`)

```dart
  testWidgets('tag diterapkan dan dibuat dari kartu bookmark', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await h.deps.highlights.toggleBookmark(verseId(1, 1, 4));

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('Kejadian 1:4'),
          matching: find.byType(BookmarkCard),
        ),
        matching: find.text('+ Tag'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('#penciptaan'));
    await tester.pumpAndSettle();
    expect(
      h.deps.highlights.tagsByVerse[verseId(1, 1, 4)]!.map((t) => t.name),
      contains('penciptaan'),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Tag baru'),
      'iman',
    );
    await tester.tap(find.text('Buat'));
    await tester.pumpAndSettle();
    expect(
      h.deps.highlights.tagsByVerse[verseId(1, 1, 4)]!.map((t) => t.name),
      containsAll(['penciptaan', 'iman']),
    );

    await tester.tap(find.text('×'));
    await tester.pumpAndSettle();
    expect(find.text('#iman'), findsOneWidget);
  });

  testWidgets('filter tag menyaring sorotan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    final id = await h.deps.highlights.createTag('iman');
    await h.deps.highlights.setHighlight(verseId(19, 23, 1), 'green');
    await h.deps.highlights.setVerseTags(verseId(19, 23, 1), [id]);

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sorotan'));
    await tester.pumpAndSettle();
    expect(find.text('Mazmur 23:1'), findsOneWidget);

    await tester.tap(find.text('iman'));
    await tester.pumpAndSettle();
    expect(find.text('Mazmur 23:1'), findsOneWidget);
    expect(find.text('Kejadian 1:3'), findsNothing);
  });
```

Catatan: label pill tag memakai nama tanpa `#` (`penciptaan`), chip di kartu memakai `#nama`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/notes_flow_test.dart`
Expected: gagal, `+ Tag` tidak ditemukan.

- [ ] **Step 3: Perluas sheet**

Di `manage_tags_sheet.dart` ganti signature dan isi body:

```dart
Future<void> showManageTagsSheet(
  BuildContext context, {
  List<int> noteIds = const [],
  List<int> verseIds = const [],
}) {
  final store = AppScope.of(context).highlights;
  final controller = TextEditingController();
  final total = noteIds.length + verseIds.length;

  return showAppSheet<void>(
    context,
    title: 'Kelola Tag',
    subtitle: total == 0
        ? 'Tag tersimpan di perangkat.'
        : 'Berlaku untuk $total item.',
    child: StatefulBuilder(
      builder: (context, setState) {
        final selectedPerNote = {
          for (final id in noteIds)
            id: {
              for (final t in store.tagsByNote[id] ?? const <TagRow>[]) t.id,
            },
        };
        final selectedPerVerse = {
          for (final id in verseIds)
            id: {
              for (final t in store.tagsByVerse[id] ?? const <TagRow>[]) t.id,
            },
        };
        Future<void> toggle(int tagId) async {
          for (final entry in selectedPerNote.entries) {
            final next = {...entry.value};
            next.contains(tagId) ? next.remove(tagId) : next.add(tagId);
            await store.setTag(entry.key, next.toList());
          }
          for (final entry in selectedPerVerse.entries) {
            final next = {...entry.value};
            next.contains(tagId) ? next.remove(tagId) : next.add(tagId);
            await store.setVerseTags(entry.key, next.toList());
          }
        }

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space8,
                children: [
                  for (final t in store.tags)
                    FilterPill(
                      label: '#${t.name}',
                      selected:
                          total > 0 &&
                          selectedPerNote.values.every(
                            (ids) => ids.contains(t.id),
                          ) &&
                          selectedPerVerse.values.every(
                            (ids) => ids.contains(t.id),
                          ),
                      onTap: total == 0
                          ? null
                          : () async {
                              await toggle(t.id);
                              setState(() {});
                            },
                    ),
                ],
              ),
              const SizedBox(height: AppTokens.space16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: AppTokens.searchHeight,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space12,
                      ),
                      decoration: BoxDecoration(
                        color: AppTokens.surfaceOf(context),
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: AppTokens.borderOf(context)),
                      ),
                      child: TextField(
                        controller: controller,
                        cursorColor: AppTokens.primary,
                        style: AppText.body13.copyWith(
                          color: AppTokens.textOf(context),
                        ),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: 'Tag baru',
                          hintStyle: AppText.body13.copyWith(
                            color: AppTokens.textFaint,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space8),
                  AppButton(
                    label: 'Buat',
                    height: AppTokens.searchHeight,
                    onPressed: () async {
                      final name = controller.text.trim();
                      if (name.isEmpty) return;
                      final id = await store.createTag(name);
                      for (final noteId in noteIds) {
                        final next = {
                          for (final t
                              in store.tagsByNote[noteId] ?? const <TagRow>[])
                            t.id,
                          id,
                        };
                        await store.setTag(noteId, next.toList());
                      }
                      for (final verseId in verseIds) {
                        final next = {
                          for (final t
                              in store.tagsByVerse[verseId] ??
                                  const <TagRow>[])
                            t.id,
                          id,
                        };
                        await store.setVerseTags(verseId, next.toList());
                      }
                      controller.clear();
                      setState(() {});
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}
```

- [ ] **Step 4: Tambah baris tag bersama di kartu**

Di `collection_cards.dart`, setelah `_swatches`:

```dart
class _TagChips extends StatelessWidget {
  const _TagChips({required this.tags, this.onTagTap});

  final List<TagRow> tags;
  final VoidCallback? onTagTap;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty && onTagTap == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.space6),
      child: Wrap(
        spacing: AppTokens.space6,
        runSpacing: AppTokens.space4,
        children: [
          for (final t in tags) RefTag(label: '#${t.name}', muted: true),
          if (onTagTap != null)
            GestureDetector(
              onTap: onTagTap,
              child: const RefTag(label: '+ Tag'),
            ),
        ],
      ),
    );
  }
}
```

`NoteCard`: tambah `this.onTagTap` + field `final VoidCallback? onTagTap;`; hapus `if (tags.isNotEmpty) RefTag(label: '#${tags.first.name}'),` di header; setelah `Text(stripNoteMarkup(...))` tambahkan:

```dart
          _TagChips(tags: tags, onTagTap: onTagTap),
```

`BookmarkCard`: tambah `this.onTagTap` + field; ganti blok `if (tags.isNotEmpty) ...[ ... ]` lama dengan:

```dart
          _TagChips(tags: tags, onTagTap: onTagTap),
```

`HighlightCard`: tambah `this.tags = const []`, `this.onTagTap` + field `final List<TagRow> tags;` dan `final VoidCallback? onTagTap;`; setelah `Container` band ayat tambahkan:

```dart
          _TagChips(tags: tags, onTagTap: onTagTap),
```

- [ ] **Step 5: Wiring layar koleksi**

`notes_screen.dart` — kartu catatan (`NoteCard`) tambah:

```dart
          onTagTap: () => showManageTagsSheet(context, noteIds: [note.id]),
```

Kartu bookmark: ganti sumber tag dan tambah handler:

```dart
    final items = store.bookmarks.where((b) {
      final label = (store.verseLabels[b.verseId] ?? '').toLowerCase();
      final tags = store.tagsByVerse[b.verseId] ?? const [];
      final matchesQuery = q.isEmpty || label.contains(q);
      final matchesTag =
          tagFilter == null || tags.any((t) => t.id == tagFilter);
      return matchesQuery && matchesTag;
    }).toList();
```

dan pada `BookmarkCard`:

```dart
          tags: store.tagsByVerse[b.verseId] ?? const [],
          onTagTap: () =>
              showManageTagsSheet(context, verseIds: [b.verseId]),
```

Kartu sorotan: filter warna + tag:

```dart
    final items = store.highlights
        .where((h) {
          final tags = store.tagsByVerse[h.verseId] ?? const [];
          return (colorFilter == null || h.color == colorFilter) &&
              (tagFilter == null || tags.any((t) => t.id == tagFilter));
        })
        .toList();
```

dan pada `HighlightCard`:

```dart
          tags: store.tagsByVerse[h.verseId] ?? const [],
          onTagTap: () =>
              showManageTagsSheet(context, verseIds: [h.verseId]),
```

Pill filter: ganti blok `if (tab == 2) for (final c in _colors) ... else for (final t in store.usedTags) ...` menjadi:

```dart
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
```

Pill "Semua" menjadi:

```dart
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
```

- [ ] **Step 6: Kartu bookmark di layar Cari**

`search_screen.dart`: ganti `tags: store.tagsByNote[b.verseId] ?? const [],` menjadi:

```dart
                                  tags:
                                      store.tagsByVerse[b.verseId] ??
                                      const [],
```

- [ ] **Step 7: Run widget tests and verify they pass**

Run: `flutter test test/notes_flow_test.dart`
Expected: semua test lulus, termasuk dua test baru.

- [ ] **Step 8: Commit**

```bash
git add lib/features/notes/manage_tags_sheet.dart lib/shared/widgets/collection_cards.dart lib/features/notes/notes_screen.dart lib/features/search/search_screen.dart test/notes_flow_test.dart
git commit -m "feat: tag editing chips on collection cards for notes, bookmarks, highlights"
```

---

### Task 3: Verifikasi penuh

- [ ] **Step 1: Analyzer**

Run: `flutter analyze`
Expected: hanya `library_private_types_in_public_api` yang sudah ada sebelumnya.

- [ ] **Step 2: Full test suite**

Run: `flutter test`
Expected: `All tests passed!`

- [ ] **Step 3: Web build**

Run: `flutter build web --release`
Expected: build sukses.

- [ ] **Step 4: Commit (jika ada perubahan sisa)**

```bash
git status --short
```

Expected: bersih.
