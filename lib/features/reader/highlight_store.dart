import 'package:drift/drift.dart';
import 'package:mobx/mobx.dart';

import '../../core/db/content_db.dart';
import '../../core/db/user_db.dart';

part 'highlight_store.g.dart';

class _NoteUndo {
  _NoteUndo(this.note, this.links, this.attachments, this.references);
  final NoteRow note;
  final List<NoteTagsCompanion> links;
  final List<AttachmentRow> attachments;
  final List<NoteReferenceRow> references;
}

// store koleksi
class HighlightStore = _HighlightStore with _$HighlightStore;

abstract class _HighlightStore with Store {
  _HighlightStore(this.db, this.content);

  final UserDb db;
  ContentDb content;

  @observable
  bool isLoading = false;

  @observable
  String? error;

  final ObservableList<NoteRow> notes = ObservableList<NoteRow>();
  final ObservableList<TagRow> tags = ObservableList<TagRow>();
  final ObservableMap<int, List<TagRow>> tagsByNote =
      ObservableMap<int, List<TagRow>>();
  final ObservableMap<int, List<TagRow>> tagsByVerse =
      ObservableMap<int, List<TagRow>>();
  final ObservableMap<int, List<AttachmentRow>> attachmentsByNote =
      ObservableMap<int, List<AttachmentRow>>();
  final ObservableMap<int, List<NoteReferenceRow>> referencesByNote =
      ObservableMap<int, List<NoteReferenceRow>>();
  final ObservableList<BookmarkRow> bookmarks = ObservableList<BookmarkRow>();
  final ObservableList<HighlightRow> highlights =
      ObservableList<HighlightRow>();
  final ObservableSet<int> selectedNoteIds = ObservableSet<int>();
  final ObservableSet<int> selectedBookmarkIds = ObservableSet<int>();
  final ObservableSet<int> selectedHighlightIds = ObservableSet<int>();
  final ObservableMap<int, String> verseLabels = ObservableMap<int, String>();

  /// Nama kitab untuk label ayat, di-cache agar toggle bookmark/sorotan tidak
  /// perlu query seluruh daftar kitab dari DB konten.
  Map<int, String>? _bookNames;

  // Cache label ayat yang dihitung di luar load() (mis. referensi baru
  // sebelum reload) agar tidak dihitung ulang setiap build.
  final Map<int, String> _labelCache = <int, String>{};

  /// Nama kitab yang sudah dimuat untuk label ayat; dipakai ulang agar tidak
  /// membangun ulang map pada setiap build `NoteReferenceCard`.
  // ignore: library_private_types_in_public_api
  Map<int, String>? get bookNames => _bookNames;

  /// Label ayat dengan cache in-memory; dipakai `NoteReferenceCard` untuk
  /// referensi yang belum masuk `verseLabels`.
  String verseLabelCached(int verseId) {
    final cached = verseLabels[verseId] ?? _labelCache[verseId];
    if (cached != null) return cached;
    final names = _bookNames ?? const <int, String>{};
    final label = verseLabelFor(names, verseId);
    _labelCache[verseId] = label;
    return label;
  }

  final List<_NoteUndo> _undo = [];
  final List<BookmarkRow> _bookmarkUndo = [];
  final List<HighlightRow> _highlightUndo = [];
  final Map<int, List<int>> _bookmarkTagUndo = {};
  final Map<int, List<int>> _highlightTagUndo = {};

  late final Computed<bool> _hasSelection = Computed(
    () =>
        selectedNoteIds.isNotEmpty ||
        selectedBookmarkIds.isNotEmpty ||
        selectedHighlightIds.isNotEmpty,
  );
  bool get hasSelection => _hasSelection.value;

  int get selectedCount =>
      selectedNoteIds.length +
      selectedBookmarkIds.length +
      selectedHighlightIds.length;

  /// Semua ayat dari sorotan yang dipilih (rentang ikut diperluas).
  List<int> get selectedHighlightVerseIds => [
    for (final h in highlights)
      if (selectedHighlightIds.contains(h.verseId)) ...highlightVerseIds(h),
  ];

  late final Computed<List<TagRow>> _usedTags = Computed(() {
    final seen = <int>{};
    final out = <TagRow>[];
    for (final map in [tagsByNote, tagsByVerse]) {
      for (final list in map.values) {
        for (final t in list) {
          if (seen.add(t.id)) out.add(t);
        }
      }
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  });
  List<TagRow> get usedTags => _usedTags.value;

  /// [bookNames] dipakai saat boot: daftar kitab sudah diambil bootstrap,
  /// jadi tidak perlu query `content.allBooks()` lagi di sini.
  @action
  Future<void> load({Map<int, String>? bookNames}) async {
    isLoading = true;
    error = null;
    try {
      notes
        ..clear()
        ..addAll(await db.allNotes());
      tags
        ..clear()
        ..addAll(await db.allTags());
      tagsByNote
        ..clear()
        ..addAll(await db.tagsByNote());
      tagsByVerse
        ..clear()
        ..addAll(await db.tagsByVerse());
      attachmentsByNote.clear();
      for (final a in await db.allAttachments()) {
        attachmentsByNote.putIfAbsent(a.noteId, () => <AttachmentRow>[]).add(a);
      }
      referencesByNote.clear();
      for (final r in await db.allNoteReferences()) {
        referencesByNote
            .putIfAbsent(r.noteId, () => <NoteReferenceRow>[])
            .add(r);
      }
      bookmarks
        ..clear()
        ..addAll(await db.allBookmarks());
      highlights
        ..clear()
        ..addAll(await db.allHighlights());
      final names = bookNames ?? await _bookNamesForLabels();
      _bookNames = names;
      verseLabels.clear();
      _labelCache.clear();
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
      for (final b in bookmarks) {
        verseLabels[b.verseId] = verseLabelFor(names, b.verseId);
        if (b.refEndVerseId != null) {
          verseLabels.putIfAbsent(
            b.refEndVerseId!,
            () => verseLabelFor(names, b.refEndVerseId!),
          );
        }
      }
      for (final h in highlights) {
        verseLabels.putIfAbsent(
          h.verseId,
          () => verseLabelFor(names, h.verseId),
        );
        if (h.refEndVerseId != null) {
          verseLabels.putIfAbsent(
            h.refEndVerseId!,
            () => verseLabelFor(names, h.refEndVerseId!),
          );
        }
      }
      // Buang pilihan yang entrinya sudah tidak ada (mis. setelah impor atau
      // hapus dari layar lain) supaya hitungan seleksi tidak menggantung.
      final noteIds = {for (final n in notes) n.id};
      selectedNoteIds.removeWhere((id) => !noteIds.contains(id));
      final bookmarkIds = {for (final b in bookmarks) b.verseId};
      selectedBookmarkIds.removeWhere((id) => !bookmarkIds.contains(id));
      final highlightIds = {for (final h in highlights) h.verseId};
      selectedHighlightIds.removeWhere((id) => !highlightIds.contains(id));
      isLoading = false;
    } catch (e) {
      error = e.toString();
      isLoading = false;
    }
  }

  /// Ganti DB konten (untuk label ayat/referensi) tanpa reload aplikasi.
  @action
  Future<void> swapContent(ContentDb newContent) async {
    content = newContent;
    _bookNames = null;
    await load();
  }

  /// Muat ulang hanya bookmark/sorotan beserta labelnya. Jauh lebih ringan
  /// daripada [load], yang juga menarik semua catatan, lampiran, referensi,
  /// dan seluruh daftar kitab.
  @action
  Future<void> _reloadVerseMarks() async {
    bookmarks
      ..clear()
      ..addAll(await db.allBookmarks());
    highlights
      ..clear()
      ..addAll(await db.allHighlights());
    tagsByVerse
      ..clear()
      ..addAll(await db.tagsByVerse());
    final names = await _bookNamesForLabels();
    for (final b in bookmarks) {
      verseLabels[b.verseId] = verseLabelFor(names, b.verseId);
      if (b.refEndVerseId != null) {
        verseLabels.putIfAbsent(
          b.refEndVerseId!,
          () => verseLabelFor(names, b.refEndVerseId!),
        );
      }
    }
    for (final h in highlights) {
      verseLabels.putIfAbsent(
        h.verseId,
        () => verseLabelFor(names, h.verseId),
      );
      if (h.refEndVerseId != null) {
        verseLabels.putIfAbsent(
          h.refEndVerseId!,
          () => verseLabelFor(names, h.refEndVerseId!),
        );
      }
    }
    final bookmarkIds = {for (final b in bookmarks) b.verseId};
    selectedBookmarkIds.removeWhere((id) => !bookmarkIds.contains(id));
    final highlightIds = {for (final h in highlights) h.verseId};
    selectedHighlightIds.removeWhere((id) => !highlightIds.contains(id));
  }

  Future<Map<int, String>> _bookNamesForLabels() async {
    final cached = _bookNames;
    if (cached != null) return cached;
    final books = await content.allBooks();
    return _bookNames = {for (final b in books) b.id: b.name};
  }

  @action
  Future<void> saveNote({
    int? id,
    required int verseId,
    required String body,
    String title = '',
    int? refEndVerseId,
    List<int> tagIds = const [],
  }) async {
    final noteId = await db.saveNote(
      id: id,
      verseId: verseId,
      body: body,
      title: title,
      refEndVerseId: refEndVerseId,
      tagIds: tagIds,
    );
    // Muat ulang hanya catatan yang berubah beserta tag-nya; catatan lain,
    // lampiran, referensi, bookmark, dan sorotan tidak perlu ditarik ulang.
    final row = await db.note(noteId);
    if (row != null) {
      notes.removeWhere((n) => n.id == noteId);
      notes.add(row);
      notes.sort((a, b) {
        final c = b.updatedAt.compareTo(a.updatedAt);
        if (c != 0) return c;
        return a.id.compareTo(b.id);
      });
    }
    final noteTags = await db.tagsOf(noteId);
    if (noteTags.isEmpty) {
      tagsByNote.remove(noteId);
    } else {
      tagsByNote[noteId] = noteTags;
    }
    if (row != null && row.verseId > 0) {
      final names = await _bookNamesForLabels();
      verseLabels[row.verseId] = verseLabelFor(names, row.verseId);
    }
  }

  /// Bookmark yang mencakup [verseId] (awal atau salah satu ayat rentang).
  BookmarkRow? bookmarkAt(int verseId) {
    for (final b in bookmarks) {
      final end = b.refEndVerseId ?? b.verseId;
      if (verseId >= b.verseId && verseId <= end) return b;
    }
    return null;
  }

  /// Sorotan yang mencakup [verseId] (awal atau salah satu ayat rentang).
  HighlightRow? highlightAt(int verseId) {
    for (final h in highlights) {
      final end = h.refEndVerseId ?? h.verseId;
      if (verseId >= h.verseId && verseId <= end) return h;
    }
    return null;
  }

  /// Tag dari seluruh ayat dalam rentang sorotan (tanpa duplikat).
  List<TagRow> tagsForHighlight(HighlightRow h) {
    final seen = <int>{};
    final out = <TagRow>[];
    for (final verseId in highlightVerseIds(h)) {
      for (final tag in tagsByVerse[verseId] ?? const <TagRow>[]) {
        if (seen.add(tag.id)) out.add(tag);
      }
    }
    return out;
  }

  @action
  Future<void> toggleBookmark(int verseId, {int? endVerseId}) async {
    await db.toggleBookmark(verseId, endVerseId: endVerseId);
    await _reloadVerseMarks();
  }

  @action
  Future<void> setHighlight(int verseId, String? color) async {
    // Ayat di dalam rentang berlaku sebagai satu kesatuan: warna baru dipasang
    // (atau dihapus) untuk seluruh rentang, seperti bookmark.
    final existing = highlightAt(verseId);
    final start = existing?.verseId ?? verseId;
    if (color == null) {
      await db.clearHighlight(start);
    } else {
      await db.setHighlight(start, color, endVerseId: existing?.refEndVerseId);
    }
    await _reloadVerseMarks();
  }

  /// Sorot/hapus sorotan beberapa ayat sekaligus sebagai satu rentang.
  @action
  Future<void> setHighlights(List<int> verseIds, String? color) async {
    if (verseIds.isEmpty) return;
    final start = verseIds.reduce((a, b) => a < b ? a : b);
    final end = verseIds.reduce((a, b) => a > b ? a : b);
    final affected = highlights.where((h) {
      final hEnd = h.refEndVerseId ?? h.verseId;
      return h.verseId <= end && hEnd >= start;
    }).toList();
    if (color == null) {
      for (final h in affected) {
        await db.clearHighlight(h.verseId);
      }
    } else {
      // Ganti warna: hapus dulu baris lama tanpa membersihkan tag ayat.
      await db.deleteHighlightRows(affected);
      await db.setHighlight(
        start,
        color,
        endVerseId: end == start ? null : end,
      );
    }
    await _reloadVerseMarks();
  }

  @action
  Future<void> setTag(int noteId, List<int> tagIds) async {
    await db.setTagLinks(noteId, tagIds);
    // Hanya peta tag catatan yang terpengaruh; catatan, lampiran, referensi,
    // dan daftar kitab tidak perlu dimuat ulang.
    final byId = {for (final t in tags) t.id: t};
    final next = tagIds
        .map((id) => byId[id])
        .whereType<TagRow>()
        .toList();
    if (next.isEmpty) {
      tagsByNote.remove(noteId);
    } else {
      tagsByNote[noteId] = next;
    }
  }

  @action
  Future<void> setVerseTags(int verseId, List<int> tagIds) async {
    await db.setVerseTagLinks(verseId, tagIds);
    // Hanya peta tag ayat yang terpengaruh; catatan dan daftar lain tidak
    // perlu dimuat ulang.
    final byId = {for (final t in tags) t.id: t};
    final next = tagIds
        .map((id) => byId[id])
        .whereType<TagRow>()
        .toList();
    if (next.isEmpty) {
      tagsByVerse.remove(verseId);
    } else {
      tagsByVerse[verseId] = next;
    }
  }

  @action
  Future<int> createTag(String name) async {
    final id = await db.createTag(name);
    // Daftar tag saja yang berubah; muat ulang penuh tidak diperlukan.
    tags
      ..clear()
      ..addAll(await db.allTags());
    return id;
  }

  @action
  void toggleSelect(int noteId) {
    selectedNoteIds.contains(noteId)
        ? selectedNoteIds.remove(noteId)
        : selectedNoteIds.add(noteId);
  }

  @action
  void toggleBookmarkSelect(int verseId) {
    selectedBookmarkIds.contains(verseId)
        ? selectedBookmarkIds.remove(verseId)
        : selectedBookmarkIds.add(verseId);
  }

  @action
  void toggleHighlightSelect(int verseId) {
    selectedHighlightIds.contains(verseId)
        ? selectedHighlightIds.remove(verseId)
        : selectedHighlightIds.add(verseId);
  }

  /// Ganti pilihan catatan dengan [ids] (untuk "tandai semua").
  @action
  void selectAllNotes(Iterable<int> ids) {
    selectedNoteIds
      ..clear()
      ..addAll(ids);
  }

  /// Ganti pilihan bookmark dengan [ids] (untuk "tandai semua").
  @action
  void selectAllBookmarks(Iterable<int> ids) {
    selectedBookmarkIds
      ..clear()
      ..addAll(ids);
  }

  /// Ganti pilihan sorotan dengan [ids] (untuk "tandai semua").
  @action
  void selectAllHighlights(Iterable<int> ids) {
    selectedHighlightIds
      ..clear()
      ..addAll(ids);
  }

  @action
  void clearSelection() {
    selectedNoteIds.clear();
    selectedBookmarkIds.clear();
    selectedHighlightIds.clear();
  }

  @action
  Future<void> deleteSelected() async {
    final ids = selectedNoteIds.toList();
    if (ids.isEmpty) return;
    _undo.clear();
    for (final id in ids) {
      NoteRow? note;
      for (final n in notes) {
        if (n.id == id) {
          note = n;
          break;
        }
      }
      if (note == null) continue;
      _undo.add(
        _NoteUndo(
          note,
          await db.linksOf([id]),
          await db.attachmentsOf(id),
          await db.referencesOf(id),
        ),
      );
    }
    await db.deleteNotes(ids);
    clearSelection();
    // Hapus dari daftar in-memory agar tidak perlu load() penuh.
    for (final id in ids) {
      notes.removeWhere((n) => n.id == id);
      tagsByNote.remove(id);
      attachmentsByNote.remove(id);
      referencesByNote.remove(id);
    }
  }

  @action
  Future<void> undoDelete() async {
    if (_undo.isEmpty) return;
    final items = List<_NoteUndo>.from(_undo);
    _undo.clear();
    await db.restoreNotes(items.map((e) => e.note).toList());
    await db.restoreTags(items.expand((e) => e.links).toList());
    for (final e in items) {
      await db.restoreAttachments(e.attachments);
      await db.restoreReferences(e.references);
    }
    await load();
  }

  @action
  Future<void> deleteSelectedBookmarks() async {
    final ids = selectedBookmarkIds.toList();
    if (ids.isEmpty) return;
    _bookmarkUndo
      ..clear()
      ..addAll(bookmarks.where((b) => ids.contains(b.verseId)));
    _bookmarkTagUndo
      ..clear()
      ..addAll({
        for (final id in ids)
          if ((tagsByVerse[id] ?? const <TagRow>[]).isNotEmpty)
            id: [for (final t in tagsByVerse[id]!) t.id],
      });
    await db.deleteBookmarks(ids);
    clearSelection();
    await _reloadVerseMarks();
  }

  @action
  Future<void> undoDeleteBookmarks() async {
    if (_bookmarkUndo.isEmpty) return;
    final rows = List<BookmarkRow>.from(_bookmarkUndo);
    final tagLinks = {
      for (final e in _bookmarkTagUndo.entries) e.key: List<int>.from(e.value),
    };
    _bookmarkUndo.clear();
    _bookmarkTagUndo.clear();
    await db.restoreBookmarks(rows);
    for (final e in tagLinks.entries) {
      await db.setVerseTagLinks(e.key, e.value);
    }
    await _reloadVerseMarks();
  }

  @action
  Future<void> deleteSelectedHighlights() async {
    final ids = selectedHighlightIds.toList();
    if (ids.isEmpty) return;
    final rows = highlights.where((h) => ids.contains(h.verseId)).toList();
    final verseIds = {for (final h in rows) ...highlightVerseIds(h)};
    _highlightUndo
      ..clear()
      ..addAll(rows);
    _highlightTagUndo
      ..clear()
      ..addAll({
        for (final id in verseIds)
          if ((tagsByVerse[id] ?? const <TagRow>[]).isNotEmpty)
            id: [for (final t in tagsByVerse[id]!) t.id],
      });
    for (final h in rows) {
      await db.clearHighlight(h.verseId);
    }
    clearSelection();
    await _reloadVerseMarks();
  }

  @action
  Future<void> undoDeleteHighlights() async {
    if (_highlightUndo.isEmpty) return;
    final rows = List<HighlightRow>.from(_highlightUndo);
    final tagLinks = {
      for (final e in _highlightTagUndo.entries) e.key: List<int>.from(e.value),
    };
    _highlightUndo.clear();
    _highlightTagUndo.clear();
    await db.restoreHighlights(rows);
    for (final e in tagLinks.entries) {
      await db.setVerseTagLinks(e.key, e.value);
    }
    await _reloadVerseMarks();
  }

  bool get canUndo =>
      _undo.isNotEmpty || _bookmarkUndo.isNotEmpty || _highlightUndo.isNotEmpty;

  /// Contoh isi koleksi seperti mockup, hanya saat DB user masih kosong.
  Future<void> seedDemo() async {
    if ((await db.allNotes()).isNotEmpty) return;
    final t1 = await db.createTag('penciptaan');
    final t2 = await db.createTag('janji');
    final t4 = await db.createTag('kasih');

    final kej13 = await db.saveNote(
      verseId: 1001003,
      body:
          'Terang pertama adalah awal karya penciptaan. Cocok direnungkan pagi ini.',
      tagIds: [t1],
    );
    await db.saveNote(
      verseId: 19023001,
      body: 'Tuhan adalah gembalaku, takkan kekurangan aku.',
      tagIds: [t2],
    );
    await db.saveNote(
      verseId: 43003016,
      body:
          'Karena begitu besar kasih Allah akan dunia ini, Ia telah '
          'mengaruniakan Anak-Nya yang tunggal.',
      tagIds: [t4],
    );
    await db.saveNote(
      verseId: 1001005,
      body:
          'Allah menamai terang itu siang, dan gelap itu malam. '
          'Jadilah petang dan pagi.',
      tagIds: [t1],
    );

    await db.saveAttachments(kej13, [
      AttachmentsCompanion.insert(
        noteId: kej13,
        kind: 'voice',
        storageKey: 'demo.wav',
        durationMs: const Value(42000),
      ),
      AttachmentsCompanion.insert(
        noteId: kej13,
        kind: 'photo',
        storageKey: 'demo-poster',
      ),
    ]);

    await db.setHighlight(1001003, 'yellow');
    await db.setHighlight(19023001, 'green');
    await db.setHighlight(43003016, 'blue');
    await db.toggleBookmark(1001003);
    await db.toggleBookmark(19023001);
    await db.toggleBookmark(43003016);
    await db.createTag('doa');
    await load();
  }
}

/// Semua id ayat yang tercakup satu baris sorotan.
List<int> highlightVerseIds(HighlightRow h) => [
  for (var v = h.verseId; v <= (h.refEndVerseId ?? h.verseId); v++) v,
];

String verseLabelFor(Map<int, String> books, int id) {
  final order = id ~/ 1000000;
  final chapter = (id % 1000000) ~/ 1000;
  final verse = id % 1000;
  final book = books[order] ?? 'Ayat';
  return '$book $chapter:$verse';
}

/// Label referensi catatan, termasuk rentang ayat bila ada.
String noteReferenceLabel(
  Map<int, String> labels,
  int startVerseId,
  int? endVerseId,
) {
  final start = labels[startVerseId] ?? 'Ayat $startVerseId';
  if (endVerseId == null || endVerseId == startVerseId) return start;
  final end = labels[endVerseId] ?? 'Ayat $endVerseId';
  final startColon = start.lastIndexOf(':');
  final endColon = end.lastIndexOf(':');
  if (startColon > 0 &&
      endColon > 0 &&
      start.substring(0, startColon) == end.substring(0, endColon)) {
    return '$start–${end.substring(endColon + 1)}';
  }
  return '$start–$end';
}
