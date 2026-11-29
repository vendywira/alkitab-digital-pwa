# Catatan Bebas + Blok Referensi Firman — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Catatan repo:** jangan commit otomatis; jalankan langkah commit hanya bila
> pengguna meminta.

**Goal:** Catatan bisa dibuat tanpa ayat utama, berisi banyak blok referensi firman yang menampilkan teks ayat dan bisa diketuk untuk membuka `/baca`.

**Architecture:** Tabel baru `note_references` menyimpan referensi per catatan dengan offset posisi (pola sama dengan lampiran). Catatan lama dimigrasikan: ayat lamanya menjadi referensi pertama. Editor dan mode baca merender blok referensi di antara segmen teks. Judul kosong ditampilkan memakai label referensi pertama.

**Tech Stack:** Flutter, MobX, drift (schema v5), `archive` untuk ZIP.

**Spec:** `docs/superpowers/specs/2026-11-29-note-references-design.md`

---

## Peta file

| File | Aksi |
| --- | --- |
| `lib/core/db/user_db.dart` | tabel + API + migrasi v5 |
| `lib/core/db/content_db.dart` | query rentang ayat |
| `lib/features/reader/highlight_store.dart` | `referencesByNote`, label, undo |
| `lib/features/notes/note_reference.dart` (baru) | kartu referensi + judul default |
| `lib/core/services/package_service.dart` | `references[]` ekspor/impor |
| `lib/app/routes/router.dart` | `verseId` default 0 |
| `lib/features/notes/note_editor_screen.dart` | state, tombol sisip, blok |
| `lib/features/notes/notes_screen.dart` | tombol +, judul kartu, pencarian |
| `lib/shared/widgets/collection_cards.dart` | `NoteCard` judul referensi |
| `test/notes_flow_test.dart` | test referensi & impor |

---

### Task 1: Skema referensi + API database

**Files:**
- Modify: `lib/core/db/user_db.dart`
- Test: `test/notes_flow_test.dart`

- [ ] **Step 1: Tambah tabel**

Setelah class `Attachments` di `lib/core/db/user_db.dart`:

```dart
@DataClassName('NoteReferenceRow')
class NoteReferences extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer()();
  IntColumn get startVerseId => integer()();
  IntColumn get endVerseId => integer().nullable()();

  /// Offset teks tempat blok tampil; null = di akhir catatan.
  IntColumn get position => integer().nullable()();
}
```

- [ ] **Step 2: Naikkan versi dan migrasi**

Ganti `int get schemaVersion => 4;` menjadi `5`, lalu di `onUpgrade` setelah blok `from < 4`:

```dart
      if (from < 5) {
        await m.createTable(noteReferences);
        final old = await select(notes).get();
        for (final n in old.where((n) => n.verseId > 0)) {
          await into(noteReferences).insert(
            NoteReferencesCompanion.insert(
              noteId: n.id,
              startVerseId: n.verseId,
              endVerseId: Value(n.refEndVerseId),
              position: const Value(0),
            ),
          );
        }
      }
```

- [ ] **Step 3: API referensi**

Setelah `attachmentsOf`, tambah:

```dart
  Future<void> saveReferences(
    int noteId,
    List<NoteReferencesCompanion> items,
  ) => transaction(() async {
    await (delete(
      noteReferences,
    )..where((r) => r.noteId.equals(noteId))).go();
    for (final r in items) {
      await into(noteReferences).insert(r);
    }
  });

  Future<List<NoteReferenceRow>> referencesOf(int noteId) =>
      (select(noteReferences)
            ..where((r) => r.noteId.equals(noteId))
            ..orderBy([(r) => OrderingTerm.asc(r.position)]))
          .get();

  Future<List<NoteReferenceRow>> allNoteReferences() =>
      select(noteReferences).get();

  Future<void> restoreReferences(List<NoteReferenceRow> rows) async {
    for (final r in rows) {
      await into(noteReferences).insertOnConflictUpdate(r);
    }
  }
```

Tambahkan juga `await (delete(noteReferences)..where((r) => r.noteId.isIn(ids))).go();`
di `deleteNotes` setelah delete attachments.

- [ ] **Step 4: Regenerasi dan cek kompilasi**

Run: `dart run build_runner build --delete-conflicting-outputs`
Run: `dart analyze lib/core/db/user_db.dart`
Expected: tanpa error.

- [ ] **Step 5: Tambah test API**

Di akhir `test/notes_flow_test.dart`:

```dart
  test('referensi catatan tersimpan dan dibaca berurutan', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 0, body: 'Catatan bebas');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 4400413,
        position: const Value(30),
      ),
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        endVerseId: const Value(1001003),
        position: const Value(10),
      ),
    ]);

    final refs = await h.user.referencesOf(id);
    expect(refs.map((r) => r.startVerseId), [1001001, 4400413]);
    expect(refs.first.endVerseId, 1001003);
  });
```

Run: `flutter test test/notes_flow_test.dart --plain-name "referensi catatan"`
Expected: PASS.

---

### Task 2: Store memuat referensi + undo

**Files:**
- Modify: `lib/features/reader/highlight_store.dart`
- Modify: `lib/core/db/user_db.dart` (`saveNote` sudah menerima `verseId` int; tidak berubah)

- [ ] **Step 1: Tambah field observable**

Di dekat `attachmentsByNote`:

```dart
  final ObservableMap<int, List<NoteReferenceRow>> referencesByNote =
      ObservableMap<int, List<NoteReferenceRow>>();
```

- [ ] **Step 2: Muat di `load()`**

Setelah loop `attachmentsByNote`:

```dart
      referencesByNote.clear();
      for (final r in await db.allNoteReferences()) {
        referencesByNote.putIfAbsent(r.noteId, () => <NoteReferenceRow>[]).add(r);
      }
```

Lalu di loop label, ganti sumber label catatan agar memakai referensi:

```dart
      for (final n in notes) {
        if (n.verseId > 0) {
          verseLabels[n.verseId] = verseLabelFor(names, n.verseId);
        }
        for (final r in referencesByNote[n.id] ?? const <NoteReferenceRow>[]) {
          verseLabels[r.startVerseId] = verseLabelFor(names, r.startVerseId);
          if (r.endVerseId != null) {
            verseLabels.putIfAbsent(
              r.endVerseId!,
              () => verseLabelFor(names, r.endVerseId!),
            );
          }
        }
      }
```

- [ ] **Step 3: Undo hapus ikut menyimpan referensi**

Ubah `_NoteUndo`:

```dart
class _NoteUndo {
  _NoteUndo(this.note, this.links, this.attachments, this.references);
  final NoteRow note;
  final List<NoteTagsCompanion> links;
  final List<AttachmentRow> attachments;
  final List<NoteReferenceRow> references;
}
```

Saat menghapus (baris `_NoteUndo(note, await db.linksOf([id])...)`):

```dart
        _NoteUndo(
          note,
          await db.linksOf([id]),
          await db.attachmentsOf(id),
          await db.referencesOf(id),
        ),
```

Saat undo, setelah `restoreAttachments`:

```dart
      await db.restoreReferences(e.references);
```

- [ ] **Step 4: Regenerasi MobX dan cek**

Run: `dart run build_runner build --delete-conflicting-outputs`
Run: `dart analyze lib/features/reader/highlight_store.dart`
Expected: tanpa error.

---

### Task 3: Widget kartu referensi + query ayat

**Files:**
- Modify: `lib/core/db/content_db.dart`
- Create: `lib/features/notes/note_reference.dart`
- Test: `test/notes_flow_test.dart`

- [ ] **Step 1: Query rentang ayat**

Setelah `chapterVerses` di `lib/core/db/content_db.dart`:

```dart
  Future<List<VerseRow>> versesBetween(int startId, int endId) =>
      (select(verses)
            ..where((v) => v.id.isBetweenValues(startId, endId))
            ..orderBy([(v) => OrderingTerm.asc(v.id)]))
          .get();
```

- [ ] **Step 2: Tulis widget**

Create `lib/features/notes/note_reference.dart`:

```dart
import 'package:flutter/material.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../reader/highlight_store.dart' show noteReferenceLabel;
import '../../shared/note_markup.dart' show stripNoteMarkup;

/// Judul tampilan: judul catatan, atau label referensi pertama.
String noteDisplayTitle(
  NoteRow note,
  List<NoteReferenceRow> references,
  Map<int, String> labels,
) {
  final title = note.title.trim();
  if (title.isNotEmpty) return title;
  if (references.isNotEmpty) {
    final first = references.first;
    final label = noteReferenceLabel(
      labels,
      first.startVerseId,
      first.endVerseId,
    );
    if (label.trim().isNotEmpty) return label;
  }
  return 'Catatan tanpa judul';
}

/// Label referensi dari baris referensi + peta label ayat global.
String referenceLabelOf(NoteReferenceRow r, Map<int, String> labels) =>
    noteReferenceLabel(labels, r.startVerseId, r.endVerseId);

/// Kartu blok firman: label + teks ayat, opsional bisa diketuk/dihapus.
class NoteReferenceCard extends StatelessWidget {
  const NoteReferenceCard({
    super.key,
    required this.reference,
    this.onTap,
    this.onRemove,
  });

  final NoteReferenceRow reference;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final label = referenceLabelOf(reference, scope.highlights.verseLabels);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppTokens.space6),
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space12,
        AppTokens.space8,
        AppTokens.space8,
        AppTokens.space12,
      ),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radius10),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.menu_book_outlined,
                  size: 15,
                  color: AppTokens.primary,
                ),
                const SizedBox(width: AppTokens.space6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.cardRef.copyWith(color: AppTokens.primary),
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    key: const Key('remove-note-reference'),
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: onRemove,
                  )
                else if (onTap != null)
                  const Icon(Icons.arrow_forward_ios, size: 12),
              ],
            ),
            const SizedBox(height: AppTokens.space6),
            FutureBuilder<List<VerseRow>>(
              future: scope.bible.db.versesBetween(
                reference.startVerseId,
                reference.endVerseId ?? reference.startVerseId,
              ),
              builder: (context, snap) {
                final verses = snap.data ?? const <VerseRow>[];
                if (verses.isEmpty) {
                  return Text(
                    '…',
                    style: AppText.body13.copyWith(
                      color: AppTokens.textOf(context),
                    ),
                  );
                }
                final text = verses
                    .map((v) => '${v.verse}. ${v.verseText}')
                    .join(' ');
                return Text(
                  stripNoteMarkup(text),
                  style: AppText.body13.copyWith(
                    height: 1.45,
                    color: AppTokens.textOf(context),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 3: Cek analyzer**

Run: `dart analyze lib/features/notes/note_reference.dart`
Expected: tanpa error.

- [ ] **Step 4: Test judul default**

Di `test/notes_flow_test.dart` tambah import `package:alkitab_pwa/features/notes/note_reference.dart` dan:

```dart
  test('judul default dari referensi pertama', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    await h.deps.highlights.load();
    final id = await h.user.saveNote(verseId: 0, body: '');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        position: const Value(0),
      ),
    ]);
    await h.deps.highlights.load();
    final note = (await h.user.allNotes()).first;
    final title = noteDisplayTitle(
      note,
      h.deps.highlights.referencesByNote[id] ?? const [],
      h.deps.highlights.verseLabels,
    );
    expect(title, isNot('Catatan tanpa judul'));
    expect(title, contains('1'));
  });
```

Run: `flutter test test/notes_flow_test.dart --plain-name "judul default"`
Expected: PASS.

---

### Task 4: Ekspor & impor referensi

**Files:**
- Modify: `lib/core/services/package_service.dart`
- Test: `test/notes_flow_test.dart`

- [ ] **Step 1: Ekspor**

Di `buildPackageBytes`, sebelum `notes.add({...})` ambil referensi:

```dart
      final references = await db.referencesOf(id);
```

Tambahkan ke map catatan setelah `'attachments': attachmentJson`:

```dart
        'references': [
          for (final r in references)
            {
              'start_verse_id': r.startVerseId,
              'end_verse_id': r.endVerseId,
              'position': r.position,
            },
        ],
```

- [ ] **Step 2: Impor — pulihkan referensi**

Di `importPackageBytes`, ubah syarat skip:

```dart
      final rawReferences = (note['references'] as List?) ?? const [];
      if (body.isEmpty &&
          title.isEmpty &&
          rawAttachments.isEmpty &&
          rawReferences.isEmpty) {
        continue;
      }
```

Setelah `db.saveAttachments(...)` (atau setelah blok lampiran), tambah:

```dart
      final refs = <NoteReferencesCompanion>[];
      for (final rawRef in rawReferences) {
        final ref = rawRef as Map;
        final start = (ref['start_verse_id'] as num?)?.toInt() ?? 0;
        if (start <= 0) continue;
        refs.add(
          NoteReferencesCompanion.insert(
            noteId: noteId,
            startVerseId: start,
            endVerseId: Value((ref['end_verse_id'] as num?)?.toInt()),
            position: Value((ref['position'] as num?)?.toInt()),
          ),
        );
      }
      // ZIP lama tidak punya references: pakai ayat utama sebagai referensi.
      if (refs.isEmpty && verseId > 0) {
        refs.add(
          NoteReferencesCompanion.insert(
            noteId: noteId,
            startVerseId: verseId,
            endVerseId: Value(refEndVerseId),
            position: const Value(0),
          ),
        );
      }
      await db.saveReferences(noteId, refs);
```

- [ ] **Step 3: Test round-trip**

Di `test/notes_flow_test.dart`:

```dart
  test('ekspor impor memulihkan referensi catatan bebas', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    final id = await h.user.saveNote(verseId: 0, body: 'Isi');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 4400413,
        position: const Value(0),
      ),
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        endVerseId: const Value(1001003),
        position: const Value(3),
      ),
    ]);
    final pkg = PackageService(h.user, storage: h.deps.storage);
    final zip = await pkg.buildPackageBytes([id]);
    await h.user.deleteNotes([id]);

    expect(await pkg.importPackageBytes(zip), 1);
    final restored = (await h.user.allNotes()).first;
    final refs = await h.user.referencesOf(restored.id);
    expect(refs.map((r) => r.startVerseId), [1001001, 4400413]);
    expect(refs.last.position, 3);
  });
```

Run: `flutter test test/notes_flow_test.dart --plain-name "memulihkan referensi"`
Expected: PASS.

---

### Task 5: Router + state editor

**Files:**
- Modify: `lib/app/routes/router.dart`
- Modify: `lib/features/notes/note_editor_screen.dart`

- [ ] **Step 1: Default ayat 0**

Di `/catatan/:id` router, ganti default `verseId`:

```dart
        verseId: int.tryParse(state.uri.queryParameters['verseId'] ?? '') ?? 0,
```

- [ ] **Step 2: State referensi di editor**

Di `_NoteEditorScreenState`, setelah `attachments`:

```dart
  final references = <NoteReferencesCompanion>[];
```

Di `_load()`, setelah memuat attachments:

```dart
        references.addAll(
          (await store.db.referencesOf(note.id)).map(
            (r) => NoteReferencesCompanion.insert(
              noteId: note.id,
              startVerseId: r.startVerseId,
              endVerseId: Value(r.endVerseId),
              position: Value(r.position),
            ),
          ),
        );
```

Untuk catatan baru dari ayat (`widget.noteId == null && widget.verseId > 0`),
setelah blok `if (widget.noteId != null)`:

```dart
    if (widget.noteId == null && widget.verseId > 0) {
      references.add(
        NoteReferencesCompanion.insert(
          noteId: 0,
          startVerseId: widget.verseId,
          endVerseId: Value(widget.endVerseId),
          position: const Value(0),
        ),
      );
    }
```

- [ ] **Step 3: Simpan referensi**

Di `_save()`, setelah `await store.db.saveAttachments(id, [...])`:

```dart
    await store.db.saveReferences(id, [
      for (final r in references) r.copyWith(noteId: Value(id)),
    ]);
```

- [ ] **Step 4: Hapus UI ayat utama**

- Hapus pemanggilan `_referenceChip(context)` dan `const SizedBox(height: AppTokens.space12)` tepat di bawahnya di dalam kartu editor.
- Hapus method `_pickReference`, `_referenceLabel`, dan `_referenceChip`.
- Field `verseId` dan `refEndVerseId` tetap (dipakai untuk seed & simpan kompatibel).

- [ ] **Step 5: Cek analyzer**

Run: `dart analyze lib/features/notes/note_editor_screen.dart lib/app/routes/router.dart`
Expected: tanpa error (mungkin ada import tak terpakai; hapus).

---

### Task 6: Tombol sisip + blok referensi di editor/mode baca

**Files:**
- Modify: `lib/features/notes/note_editor_screen.dart`
- Modify: `lib/features/notes/note_reference.dart` (impor)

- [ ] **Step 1: Tambah aksi app bar**

Di `actions` `AppTopBar`, sebelum tombol Simpan/Edit:

```dart
          if (editing)
            GestureDetector(
              key: const Key('insert-note-reference'),
              behavior: HitTestBehavior.opaque,
              onTap: _insertReference,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppTokens.space10),
                child: Icon(
                  Icons.menu_book_outlined,
                  size: 20,
                  color: Colors.white,
                ),
              ),
            ),
```

- [ ] **Step 2: Method sisip**

Tambahkan import `note_reference.dart`, lalu:

```dart
  Future<void> _insertReference() async {
    final scope = AppScope.of(context);
    final last = references.isEmpty ? null : references.last;
    final fallback =
        last?.startVerseId.value ??
        (verseId > 0
            ? verseId
            : scope.bible.bookId * 1000000 +
                  scope.bible.chapter * 1000 +
                  (scope.bible.rangeStart > 0 ? scope.bible.rangeStart : 1));
    final picked = await showModalBottomSheet<_NoteRefSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radiusLg),
        ),
      ),
      builder: (_) => _ReferenceSheet(startVerseId: fallback),
    );
    if (picked == null || !mounted) return;

    final segment = _activeSegment;
    final text = segment.controller.text;
    final caret =
        (segment.controller.selection.isValid
                ? segment.controller.selection.baseOffset
                : text.length)
            .clamp(0, text.length);
    final newline = text.indexOf('\n', caret);
    final anchor =
        _segmentStart(segment) + (newline == -1 ? text.length : newline);
    setState(() {
      _mergeSegments();
      references.add(
        NoteReferencesCompanion.insert(
          noteId: widget.noteId ?? 0,
          startVerseId: picked.verseId,
          endVerseId: Value(picked.endVerseId),
          position: Value(anchor),
        ),
      );
      _rebuildSegments();
    });
  }

  Future<void> _openReference(int startVerseId, int? endVerseId) async {
    final bible = AppScope.of(context).bible;
    await bible.open(startVerseId ~/ 1000000, (startVerseId % 1000000) ~/ 1000);
    bible.rangeStart = startVerseId % 1000;
    bible.rangeEnd = (endVerseId ?? startVerseId) % 1000;
    if (mounted) context.go('/baca');
  }
```

- [ ] **Step 3: Segmen ikut referensi**

Ubah `_NoteSegment`:

```dart
class _NoteSegment {
  _NoteSegment({
    required this.controller,
    required this.previous,
    required this.attachments,
    required this.references,
    required this.separator,
  });

  final NoteTextController controller;
  final FocusNode focus = FocusNode();
  final List<AttachmentsCompanion> attachments;
  final List<NoteReferencesCompanion> references;
  final bool separator;
  String previous;
}
```

Di `_rebuildSegments`:

```dart
    for (final r in references) {
      stops.add(_snapToLineEnd(text, r.position.value ?? text.length));
    }
```

dan di `_NoteSegment(...)`:

```dart
        references: [
          for (final r in references)
            if (_snapToLineEnd(text, r.position.value ?? text.length) == end) r,
        ],
```

Di `_mergeSegments`, setelah loop attachments:

```dart
      for (final r in s.references) {
        mergedRefs.add(
          r.copyWith(position: Value(text.length)),
        );
      }
```

dengan `final mergedRefs = <NoteReferencesCompanion>[];` di atas dan setelah loop:

```dart
    references
      ..clear()
      ..addAll(mergedRefs);
```

- [ ] **Step 4: Render di edit mode**

Di `_editBody`, setelah loop attachments per segmen:

```dart
        for (final r in _segments[i].references)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.space8),
            child: NoteReferenceCard(
              reference: NoteReferenceRow(
                id: 0,
                noteId: r.noteId.value,
                startVerseId: r.startVerseId.value,
                endVerseId: r.endVerseId.value,
                position: r.position.value,
              ),
              onRemove: () => setState(() {
                _mergeSegments();
                references.remove(r);
                _rebuildSegments();
              }),
            ),
          ),
```

- [ ] **Step 5: Render di mode baca**

Di `_readOnlyBody`:

- ubah kondisi kosong:

```dart
    if (text.trim().isEmpty && attachments.isEmpty && references.isEmpty) {
```

- ubah `anchored` menjadi widget dan masukkan referensi:

```dart
    final anchored = <int, List<Widget>>{};
    final trailing = <Widget>[];
    for (final a in attachments) {
      final pos = a.position.value;
      if (pos == null) {
        trailing.add(_attachmentTile(a));
      } else {
        anchored.putIfAbsent(pos.clamp(0, text.length), () => []).add(
          _attachmentTile(a),
        );
      }
    }
    for (final r in references) {
      final row = NoteReferenceRow(
        id: 0,
        noteId: widget.noteId ?? 0,
        startVerseId: r.startVerseId.value,
        endVerseId: r.endVerseId.value,
        position: r.position.value,
      );
      final card = NoteReferenceCard(
        reference: row,
        onTap: () => _openReference(row.startVerseId, row.endVerseId),
      );
      final pos = r.position.value;
      if (pos == null) {
        trailing.add(card);
      } else {
        anchored.putIfAbsent(pos.clamp(0, text.length), () => []).add(card);
      }
    }
```

- hapus loop `attachments`/`trailing` lama yang duplikat; `cardsUpTo` tetap:

```dart
    List<Widget> cardsUpTo(int limit) {
      final out = <Widget>[];
      for (final pos in positions) {
        if (pos > limit || emitted.contains(pos)) continue;
        emitted.add(pos);
        out.addAll(anchored[pos]!);
      }
      return out;
    }
```

- loop akhir `for (final a in trailing) blocks.add(_attachmentTile(a));` diganti:

```dart
    blocks.addAll(trailing);
```

- [ ] **Step 6: Cek analyzer**

Run: `dart analyze lib/features/notes`
Expected: tanpa error.

---

### Task 7: Tab Catatan — tambah catatan & judul default

**Files:**
- Modify: `lib/features/notes/notes_screen.dart`
- Modify: `lib/shared/widgets/collection_cards.dart`
- Test: `test/notes_flow_test.dart`

- [ ] **Step 1: Tombol tambah catatan**

Di `AppTopBar` `actions`, untuk `tab == 0` tambahkan tombol sebelum Impor:

```dart
                tab == 0
                    ? _BarChip(
                        label: '+ Catatan',
                        filled: false,
                        onTap: () {
                          if (context.mounted) context.push('/catatan/baru');
                        },
                      )
                    : const SizedBox.shrink(),
```

- [ ] **Step 2: Kartu memakai judul default**

Di `_notes()` ganti `NoteCard(...)`:

```dart
          final refs = store.referencesByNote[note.id] ?? const [];
          final refLabel = refs.isEmpty
              ? ''
              : referenceLabelOf(refs.first, store.verseLabels);
          return NoteCard(
            note: note,
            title: noteDisplayTitle(note, refs, store.verseLabels),
            reference: refLabel,
            referenceCount: refs.length,
```

Import `note_reference.dart` di `notes_screen.dart`.

- [ ] **Step 3: Ubah `NoteCard`**

Ganti parameter dan header kartu:

```dart
  const NoteCard({
    required this.note,
    required this.title,
    this.reference = '',
    this.referenceCount = 0,
    ...
  });

  final NoteRow note;
  final String title;
  final String reference;
  final int referenceCount;
```

Di build, ganti `Expanded(child: Text(reference, ...))` dengan:

```dart
              Expanded(
                child: Text(
                  reference.isEmpty ? title : reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardRef,
                ),
              ),
              if (referenceCount > 1)
                RefTag(label: '+${referenceCount - 1} ayat'),
```

dan hapus blok lama `if (note.title.trim().isNotEmpty) ...`. Teks isi tetap
`stripNoteMarkup(note.body)`; bila body kosong tampilkan `title` sebagai isi?
Tidak: biarkan kosong.

- [ ] **Step 4: Pencarian ikut referensi**

Di filter `_notes()`:

```dart
      final refText = (store.referencesByNote[n.id] ?? const [])
          .map((r) => referenceLabelOf(r, store.verseLabels))
          .join(' ')
          .toLowerCase();
      final matchesQuery =
          q.isEmpty ||
          n.body.toLowerCase().contains(q) ||
          n.title.toLowerCase().contains(q) ||
          refText.contains(q);
```

- [ ] **Step 5: Widget test tombol tambah**

Di `test/notes_flow_test.dart` tambah test:

```dart
  testWidgets('tab catatan punya tombol tambah catatan bebas', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    expect(find.text('+ Catatan'), findsOneWidget);
    await tester.tap(find.text('+ Catatan'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('note-title')), findsOneWidget);
  });
```

Run: `flutter test test/notes_flow_test.dart --plain-name "tombol tambah"`
Expected: PASS.

---

### Task 8: Test alur referensi di editor

**Files:**
- Test: `test/notes_flow_test.dart`

- [ ] **Step 1: Widget test blok referensi tampil**

```dart
  testWidgets('mode baca menampilkan blok referensi firman', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    final id = await h.user.saveNote(verseId: 0, body: 'Penjelasan');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        position: const Value(0),
      ),
    ]);
    await h.deps.highlights.load();
    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteReferenceCard), findsOneWidget);
    expect(find.textContaining('1'), findsWidgets);
  });
```

Import `note_reference.dart` di test.

Run: `flutter test test/notes_flow_test.dart --plain-name "blok referensi"`
Expected: PASS.

---

### Task 9: Verifikasi menyeluruh

- [ ] **Step 1: Format & analisis**

Run: `dart format lib test`
Run: `dart analyze lib test`
Expected: hanya info lama (`library_private_types_in_public_api`, `unnecessary_import` di harness).

- [ ] **Step 2: Semua test**

Run: `flutter test`
Expected: `All tests passed!`, exit 0.

- [ ] **Step 3: Build web**

Run: `flutter build web --release`
Expected: `✓ Built build/web`.

- [ ] **Step 4: Uji manual singkat**

1. Tab Catatan → "+ Catatan" → tulis judul/isi → "Sisipkan ayat" → pilih
   Yohanes 3:16 → simpan.
2. Buka catatan → blok firman tampil dengan teks ayat; ketuk → pindah ke
   `/baca` di Yohanes 3:16.
3. Buka catatan lama (dibuat dari reader) → ayat lamanya tampil sebagai blok
   referensi pertama.
4. Ekspor catatan → impor di perangkat/akun lain → blok referensi ikut.
5. Judul kosong → kartu daftar memakai label referensi pertama.

---

## Catatan implementasi

- `verseId`/`refEndVerseId` tetap disimpan untuk kompatibilitas; UI tidak lagi
  menampilkannya.
- Gunakan `NoteReferencesCompanion` untuk referensi yang belum tersimpan
  (pola sama dengan lampiran).
- Jangan menampilkan label untuk `verse_id == 0`.
- Migrasi v5: `m.createTable` lalu seeding; drift menjalankan dalam transaksi.
