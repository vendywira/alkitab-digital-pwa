import 'dart:async';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/note_markup.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/note_formatting.dart';
import '../reader/reference_picker_sheet.dart';
import '../video_player/video_sheet.dart';
import 'attachment_sheet.dart';
import 'note_reference.dart';
import 'tag_sheet.dart';

/// Editor catatan (mockup 9): bar + toolbar + baris tag + kartu isi.
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({
    required this.noteId,
    required this.verseId,
    this.endVerseId,
    this.reference,
    super.key,
  });

  final int? noteId;
  final int verseId;

  /// Ayat terakhir bila catatan dibuat dari rentang ayat.
  final int? endVerseId;
  final String? reference;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final body = NoteTextController();
  final title = TextEditingController();
  final titleFocus = FocusNode();
  final tags = <TagRow>[];
  final attachments = <AttachmentsCompanion>[];
  final references = <NoteReferencesCompanion>[];
  bool loading = true;
  bool saving = false;

  /// Riwayat undo/redo isi editor. Snapshot menyimpan judul, teks, format,
  /// lampiran, referensi, dan tag supaya semua aksi bisa dibatalkan utuh.
  final _undoStack = <_EditorSnapshot>[];
  final _redoStack = <_EditorSnapshot>[];
  final _historyRevision = ValueNotifier<int>(0);
  _EditorSnapshot? _stable;
  bool _historyReady = false;
  bool _applyingSnapshot = false;
  bool _typing = false;
  DateTime? _lastTypingAt;
  Timer? _typingIdle;
  String _lastTitle = '';

  /// Ketikan dalam jeda ini digabung menjadi satu langkah undo.
  static const _typingGroup = Duration(milliseconds: 700);

  /// Batas kasar memori riwayat; snapshot besar dipangkas lebih dulu.
  static const _historyByteLimit = 2 * 1024 * 1024;

  /// Catatan baru langsung bisa ditulis; catatan yang sudah ada dibuka
  /// dalam mode baca dan baru bisa diubah lewat tombol Edit.
  bool editing = false;
  late int verseId = widget.verseId;
  int? refEndVerseId;

  /// Isi catatan dipecah per baris lampiran saat mengedit, supaya lampiran
  /// tampil di alur yang sama seperti mode baca.
  final _segments = <_NoteSegment>[];

  @override
  void initState() {
    super.initState();
    editing = widget.noteId == null;
    refEndVerseId = widget.endVerseId;
    title.addListener(_onTitleChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final store = AppScope.of(context).highlights;
    if (widget.noteId != null) {
      final note = await store.db.note(widget.noteId!);
      if (note != null) {
        verseId = note.verseId;
        refEndVerseId = note.refEndVerseId;
        title.text = note.title;
        body.load(note.body);
        tags.addAll(await store.db.tagsOf(note.id));
        attachments.addAll(
          (await store.db.attachmentsOf(note.id)).map(
            (a) => AttachmentsCompanion.insert(
              noteId: note.id,
              kind: a.kind,
              storageKey: a.storageKey,
              bytesSize: Value(a.bytesSize),
              durationMs: Value(a.durationMs),
              position: Value(a.position),
            ),
          ),
        );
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
      }
    }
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
    if (editing) _rebuildSegments();
    if (!mounted) return;
    setState(() => loading = false);
    _lastTitle = title.text;
    _historyReady = true;
    _stable = _capture();
  }

  @override
  void dispose() {
    _typingIdle?.cancel();
    _historyRevision.dispose();
    _disposeSegments(_segments);
    body.dispose();
    title.removeListener(_onTitleChanged);
    title.dispose();
    titleFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = AppScope.of(context).highlights;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => saving = true);
    _mergeSegments();
    final noteTitle = title.text.trim();
    final id =
        widget.noteId ??
        await store.db.saveNote(
          verseId: verseId,
          body: body.serialize(),
          title: noteTitle,
          refEndVerseId: refEndVerseId,
          tagIds: [for (final t in tags) t.id],
        );
    if (widget.noteId != null) {
      await store.db.saveNote(
        id: widget.noteId,
        verseId: verseId,
        body: body.serialize(),
        title: noteTitle,
        refEndVerseId: refEndVerseId,
        tagIds: [for (final t in tags) t.id],
      );
    }
    await store.db.saveAttachments(id, [
      for (final a in attachments) a.copyWith(noteId: Value(id)),
    ]);
    await store.db.saveReferences(id, [
      for (final r in references) r.copyWith(noteId: Value(id)),
    ]);
    await store.load();
    if (!mounted) return;
    _clearHistory();
    _lastTitle = title.text;
    _stable = _capture();
    if (widget.noteId == null) {
      context.pop();
    } else {
      setState(() {
        editing = false;
        saving = false;
      });
    }
    messenger.showSnackBar(const SnackBar(content: Text('Catatan disimpan')));
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            _shortcutUndo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true):
            _shortcutUndo,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): _shortcutRedo,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          meta: true,
          shift: true,
        ): _shortcutRedo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true):
            _shortcutRedo,
      },
      child: Scaffold(
      appBar: AppTopBar(
        leading: GestureDetector(
          onTap: () => context.pop(),
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '‹',
                style: TextStyle(
                  fontFamily: AppTokens.fontFamily,
                  fontSize: AppTokens.fs20,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
              const SizedBox(width: AppTokens.space6),
              Flexible(
                child: Text(
                  'Catatan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.appBar.copyWith(fontSize: AppTokens.fs15),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (editing)
            ValueListenableBuilder<int>(
              valueListenable: _historyRevision,
              builder: (context, _, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HistoryButton(
                    key: const Key('note-undo'),
                    icon: Icons.undo,
                    tooltip: 'Urungkan',
                    onTap: _undoStack.isEmpty ? null : _undoEdit,
                  ),
                  _HistoryButton(
                    key: const Key('note-redo'),
                    icon: Icons.redo,
                    tooltip: 'Ulangi',
                    onTap: _redoStack.isEmpty ? null : _redoEdit,
                  ),
                  const SizedBox(width: AppTokens.space4),
                ],
              ),
            ),
          GestureDetector(
            onTap: loading || saving
                ? null
                : editing
                ? _save
                : () {
                    setState(() {
                      editing = true;
                      _rebuildSegments();
                    });
                    _clearHistory();
                    _lastTitle = title.text;
                    _stable = _capture();
                  },
            behavior: HitTestBehavior.opaque,
            child: Text(
              saving
                  ? 'Menyimpan…'
                  : editing
                  ? 'Simpan'
                  : 'Edit',
              style: AppText.meta11.copyWith(color: const Color(0xFFC5CAE9)),
            ),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (editing)
                  TextFieldTapRegion(
                    child: _Toolbar(
                      controller: _activeSegment.controller,
                      onBold: () => _applyFormatting(
                        _activeSegment.controller.toggleBold,
                      ),
                      onItalic: () => _applyFormatting(
                        _activeSegment.controller.toggleItalic,
                      ),
                      onUnderline: () => _applyFormatting(
                        _activeSegment.controller.toggleUnderline,
                      ),
                      onBullets: () => _applyFormatting(
                        _activeSegment.controller.insertBullet,
                      ),
                      onNumbers: () => _applyFormatting(
                        _activeSegment.controller.insertNumbered,
                      ),
                      onIndent: () => _applyFormatting(
                        () => _activeSegment.controller.indentList(
                          increase: true,
                        ),
                      ),
                      onOutdent: () => _applyFormatting(
                        () => _activeSegment.controller.indentList(
                          increase: false,
                        ),
                      ),
                      onQuote: () => _applyFormatting(
                        _activeSegment.controller.toggleQuote,
                      ),
                      onTypography: _openTypography,
                      onAttach: _pickAttachment,
                      onReference: _insertReference,
                    ),
                  ),
                if (editing || tags.isNotEmpty)
                  _TagRow(
                    tags: tags,
                    readOnly: !editing,
                    onAdd: () async {
                      final picked = await showTagSheet(context);
                      if (picked != null &&
                          mounted &&
                          !tags.any((t) => t.id == picked.id)) {
                        _beginEdit();
                        setState(() => tags.add(picked));
                        _endEdit();
                      }
                    },
                    onRemove: (t) {
                      _beginEdit();
                      setState(() => tags.remove(t));
                      _endEdit();
                    },
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppTokens.space16,
                      AppTokens.space12,
                      AppTokens.space16,
                      AppTokens.space24,
                    ),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppTokens.space16),
                        decoration: BoxDecoration(
                          color: AppTokens.surfaceOf(context),
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          border: Border.all(
                            color: AppTokens.borderOf(context),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (editing)
                              TextField(
                                key: const Key('note-title'),
                                controller: title,
                                focusNode: titleFocus,
                                maxLines: 1,
                                cursorColor: AppTokens.primary,
                                textInputAction: TextInputAction.next,
                                style: TextStyle(
                                  fontFamily: AppTokens.fontFamily,
                                  fontSize: AppTokens.fs18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTokens.textOf(context),
                                ),
                                decoration: InputDecoration(
                                  isCollapsed: true,
                                  border: InputBorder.none,
                                  hintText: 'Judul catatan',
                                  hintStyle: TextStyle(
                                    fontFamily: AppTokens.fontFamily,
                                    fontSize: AppTokens.fs18,
                                    fontWeight: FontWeight.bold,
                                    color: AppTokens.textFaint,
                                  ),
                                ),
                              )
                            else if (title.text.trim().isNotEmpty)
                              Text(
                                title.text.trim(),
                                style: TextStyle(
                                  fontFamily: AppTokens.fontFamily,
                                  fontSize: AppTokens.fs18,
                                  fontWeight: FontWeight.bold,
                                  height: 1.3,
                                  color: AppTokens.textOf(context),
                                ),
                              ),
                            if (editing || title.text.trim().isNotEmpty)
                              const SizedBox(height: AppTokens.space12),
                            if (editing)
                              ..._editBody(context)
                            else
                              _readOnlyBody(context),
                            const SizedBox(height: AppTokens.space6),
                            Text(
                              'Tersimpan offline · TB',
                              style: AppText.meta11,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }

  void _shortcutUndo() {
    if (editing) _undoEdit();
  }

  void _shortcutRedo() {
    if (editing) _redoEdit();
  }

  /// Segmen terakhir yang difokuskan; tombol toolbar tetap mengenai segmen
  /// itu walau fokus pindah ke tombol.
  _NoteSegment? _lastActive;

  /// Segmen yang sedang difokuskan, atau segmen terakhir bila belum ada.
  _NoteSegment get _activeSegment {
    for (final s in _segments) {
      if (s.focus.hasFocus) return s;
    }
    return _lastActive ?? _segments.last;
  }

  /// Susun ulang segmen dari teks gabungan dan posisi lampiran terkini.
  ///
  /// Setiap lampiran menjadi batas segmen di akhir barisnya, jadi kolom
  /// isian dan kartu lampiran tampil berselang-seling seperti mode baca.
  void _rebuildSegments() {
    final previous = [..._segments];
    _segments.clear();
    _lastActive = null;
    final text = body.text;
    final stops = <int>{};
    for (final a in attachments) {
      if (a.position.value == 0) continue;
      stops.add(_snapToLineEnd(text, a.position.value ?? text.length));
    }
    for (final r in references) {
      if (r.position.value == 0) continue;
      stops.add(_snapToLineEnd(text, r.position.value ?? text.length));
    }
    final sorted = stops.toList()..sort();
    var start = 0;
    var line = 0;

    void addSegment(int end, bool separator) {
      final slice = text.substring(start, end);
      final lines = slice.split('\n').length;
      final controller = NoteTextController()
        ..text = slice
        ..formats = _sliceFormats(body.formats, start, end)
        ..quoteLines = [
          for (var i = 0; i < lines; i++)
            line + i < body.quoteLines.length && body.quoteLines[line + i],
        ];
      final segment = _NoteSegment(
        controller: controller,
        previous: slice,
        attachments: [
          for (final a in attachments)
            if (a.position.value != 0 &&
                _snapToLineEnd(text, a.position.value ?? text.length) == end)
              a,
        ],
        references: [
          for (final r in references)
            if (r.position.value != 0 &&
                _snapToLineEnd(text, r.position.value ?? text.length) == end)
              r,
        ],
        separator: separator,
      );
      segment.focus.addListener(() {
        if (segment.focus.hasFocus) _lastActive = segment;
      });
      _segments.add(segment);
      start = end + (separator ? 1 : 0);
      line += lines;
    }

    for (final stop in sorted) {
      addSegment(stop, stop < text.length);
    }
    if (sorted.isEmpty || sorted.last < text.length) {
      addSegment(text.length, false);
    }
    _disposeSegments(previous);
  }

  void _disposeSegments(List<_NoteSegment> segments) {
    if (segments.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final s in segments) {
        s.controller.dispose();
        s.focus.dispose();
      }
    });
  }

  // --- Riwayat undo/redo ---------------------------------------------------

  void _onTitleChanged() {
    if (!_historyReady || _applyingSnapshot) return;
    if (title.text == _lastTitle) return;
    _lastTitle = title.text;
    _recordTyping();
  }

  /// Rekam keadaan sekarang sebagai titik undo untuk perubahan berikutnya.
  void _beginEdit() {
    if (!_historyReady || _applyingSnapshot) return;
    _commitTyping();
    final stable = _stable;
    if (stable != null) _pushUndo(stable);
  }

  /// Tutup satu langkah perubahan: jadikan keadaan sekarang titik stabil.
  void _endEdit() {
    if (!_historyReady || _applyingSnapshot) return;
    _stable = _capture();
    _lastTitle = title.text;
    _historyRevision.value++;
  }

  /// Ketikan beruntun dalam jeda singkat menjadi satu langkah undo.
  void _recordTyping() {
    if (!_historyReady || _applyingSnapshot) return;
    final now = DateTime.now();
    final newGroup =
        !_typing ||
        _lastTypingAt == null ||
        now.difference(_lastTypingAt!) > _typingGroup;
    if (newGroup) {
      final stable = _stable;
      if (stable != null) _pushUndo(stable);
      _typing = true;
    }
    _lastTypingAt = now;
    _typingIdle?.cancel();
    _typingIdle = Timer(_typingGroup, _closeTypingGroup);
    _historyRevision.value++;
  }

  void _closeTypingGroup() {
    if (!_typing) return;
    _typing = false;
    if (!mounted || !_historyReady) return;
    _stable = _capture();
    _lastTitle = title.text;
  }

  /// Ketikan yang masih berjalan diselesaikan sebelum aksi lain, supaya undo
  /// aksi itu tidak ikut menghapus ketikan sebelumnya.
  void _commitTyping() {
    _typingIdle?.cancel();
    if (!_typing) return;
    _typing = false;
    if (mounted && _historyReady) {
      _stable = _capture();
      _lastTitle = title.text;
    }
  }

  /// Jalankan aksi toolbar sebagai satu langkah undo.
  void _applyFormatting(VoidCallback action) {
    _beginEdit();
    action();
    _endEdit();
  }

  void _pushUndo(_EditorSnapshot snapshot) {
    _undoStack.add(snapshot);
    _redoStack.clear();
    _trimHistory();
    _historyRevision.value++;
  }

  /// Batasi riwayat berdasarkan jumlah langkah dan perkiraan ukuran memori.
  void _trimHistory() {
    while (_undoStack.length > 100) {
      _undoStack.removeAt(0);
    }
    var bytes = 0;
    for (final s in _undoStack) {
      bytes += s.estimatedBytes;
    }
    for (final s in _redoStack) {
      bytes += s.estimatedBytes;
    }
    while (bytes > _historyByteLimit && _undoStack.length > 1) {
      bytes -= _undoStack.removeAt(0).estimatedBytes;
    }
  }

  void _undoEdit() {
    if (!_historyReady) return;
    _commitTyping();
    if (_undoStack.isEmpty) return;
    final current = _capture();
    final target = _undoStack.removeLast();
    _redoStack.add(current);
    _trimHistory();
    _applySnapshot(target);
  }

  void _redoEdit() {
    if (!_historyReady) return;
    _commitTyping();
    if (_redoStack.isEmpty) return;
    final current = _capture();
    final target = _redoStack.removeLast();
    _undoStack.add(current);
    _trimHistory();
    _applySnapshot(target);
  }

  void _clearHistory() {
    _typingIdle?.cancel();
    _typing = false;
    _undoStack.clear();
    _redoStack.clear();
    _historyRevision.value++;
  }

  /// Keadaan lengkap editor saat ini; dipakai sebagai snapshot undo.
  _EditorSnapshot _capture() {
    _mergeSegments();
    final hasSegments = _segments.isNotEmpty;
    return _EditorSnapshot(
      title: title.text,
      text: body.text,
      formats: List.of(body.formats),
      quoteLines: List.of(body.quoteLines),
      attachments: List.of(attachments),
      references: List.of(references),
      tags: List.of(tags),
      activeIndex: hasSegments ? _segments.indexOf(_activeSegment) : -1,
      caret: hasSegments
          ? _activeSegment.controller.selection.baseOffset
          : 0,
      titleFocused: titleFocus.hasFocus,
      titleSelection: title.selection,
    );
  }

  void _applySnapshot(_EditorSnapshot snapshot) {
    _applyingSnapshot = true;
    _typingIdle?.cancel();
    _typing = false;
    title.text = snapshot.title;
    body.text = snapshot.text;
    body.formats = List.of(snapshot.formats);
    body.quoteLines = List.of(snapshot.quoteLines);
    attachments
      ..clear()
      ..addAll(snapshot.attachments);
    references
      ..clear()
      ..addAll(snapshot.references);
    tags
      ..clear()
      ..addAll(snapshot.tags);
    _rebuildSegments();
    _lastTitle = snapshot.title;
    _stable = snapshot;
    _applyingSnapshot = false;
    _historyRevision.value++;
    setState(() {});
    // Kembalikan fokus dan kursor ke posisi saat snapshot diambil.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (snapshot.titleFocused) {
        titleFocus.requestFocus();
        title.selection = snapshot.titleSelection;
        return;
      }
      if (_segments.isEmpty) return;
      final index = snapshot.activeIndex.clamp(0, _segments.length - 1);
      final segment = _segments[index];
      segment.focus.requestFocus();
      segment.controller.selection = TextSelection.collapsed(
        offset: snapshot.caret.clamp(0, segment.controller.text.length),
      );
    });
  }

  /// Sidik jari format untuk mendeteksi perubahan dari panel format teks.
  static String _formatFingerprint(List<NoteFormat> formats) => [
    for (final f in formats)
      '${f.start}:${f.end}:${f.mask}:${f.fontSize}:${f.color}:'
          '${f.fontFamily}:${f.textAlign}',
  ].join('|');

  /// Gabungkan segmen menjadi teks lengkap, format, dan posisi lampiran.
  void _mergeSegments() {
    if (_segments.isEmpty) return;
    final text = StringBuffer();
    final formats = <NoteFormat>[];
    final quotes = <bool>[];
    final merged = <AttachmentsCompanion>[];
    final mergedRefs = <NoteReferencesCompanion>[];
    // Blok posisi 0 tampil sebelum baris pertama; jangan ikut dihitung
    // ulang dari segmen.
    final leading = [
      for (final a in attachments)
        if (a.position.value == 0) a,
    ];
    final leadingRefs = [
      for (final r in references)
        if (r.position.value == 0) r,
    ];
    for (final s in _segments) {
      final slice = s.controller.text;
      final offset = text.length;
      text.write(slice);
      for (final f in s.controller.formats) {
        formats.add(
          NoteFormat(
            offset + f.start,
            offset + f.end,
            f.mask,
            fontSize: f.fontSize,
            color: f.color,
            fontFamily: f.fontFamily,
            textAlign: f.textAlign,
          ),
        );
      }
      final lines = slice.split('\n').length;
      for (var i = 0; i < lines; i++) {
        quotes.add(
          i < s.controller.quoteLines.length && s.controller.quoteLines[i],
        );
      }
      for (final a in s.attachments) {
        merged.add(a.copyWith(position: Value(text.length)));
      }
      for (final r in s.references) {
        mergedRefs.add(r.copyWith(position: Value(text.length)));
      }
      if (s.separator) text.write('\n');
    }
    body.text = text.toString();
    body.formats = formats;
    body.quoteLines = quotes;
    attachments
      ..clear()
      ..addAll(leading)
      ..addAll(merged);
    references
      ..clear()
      ..addAll(leadingRefs)
      ..addAll(mergedRefs);
  }

  int _segmentStart(_NoteSegment segment) {
    var offset = 0;
    for (final s in _segments) {
      if (identical(s, segment)) return offset;
      offset += s.controller.text.length + (s.separator ? 1 : 0);
    }
    return offset;
  }

  /// Geser posisi ke akhir baris supaya batas segmen tidak memotong baris.
  static int _snapToLineEnd(String text, int offset) {
    final newline = text.indexOf('\n', offset.clamp(0, text.length));
    return newline == -1 ? text.length : newline;
  }

  void _removeAttachment(AttachmentsCompanion a) {
    _beginEdit();
    setState(() {
      for (final s in _segments) {
        s.attachments.removeWhere((x) => identical(x, a));
      }
      _mergeSegments();
      _rebuildSegments();
      _renumberAllLists();
    });
    _endEdit();
  }

  /// Sisipkan baris kosong tepat setelah blok baru, supaya pengguna bisa
  /// langsung menulis penjelasan di bawahnya. Dipanggil sebelum merge.
  void _insertBlankLine(_NoteSegment segment, int anchor) {
    final rel = (anchor - _segmentStart(segment)).clamp(
      0,
      segment.controller.text.length,
    );
    final text = segment.controller.text;
    segment.controller.value = TextEditingValue(
      text: '${text.substring(0, rel)}\n${text.substring(rel)}',
      selection: TextSelection.collapsed(offset: rel + 1),
    );
    segment.previous = segment.controller.text;
  }

  void _removeReference(NoteReferencesCompanion r) {
    _beginEdit();
    setState(() {
      for (final s in _segments) {
        s.references.removeWhere((x) => identical(x, r));
      }
      references.removeWhere((x) => identical(x, r));
      _mergeSegments();
      _rebuildSegments();
      _renumberAllLists();
    });
    _endEdit();
  }

  /// Saat mengetik: lanjutkan nomor setelah Enter di baris bernomor, lalu
  /// rapikan nomor di segmen itu saat jumlah baris berubah.
  ///
  /// ponytail: daftar bernomor tidak dirapikan lintas lampiran (satu segmen
  /// per lampiran). Tambah nomor global bila daftar lintas media dibutuhkan.
  void _onSegmentChanged(_NoteSegment segment) {
    final previous = segment.previous;
    final current = segment.controller.text;
    segment.previous = current;
    final caret = segment.controller.selection.baseOffset;
    if (previous == current) return;
    _recordTyping();
    segment.controller.syncQuoteLines(previous);
    final insertedNewline =
        current.length == previous.length + 1 &&
        caret > 0 &&
        caret <= current.length &&
        current[caret - 1] == '\n' &&
        current.replaceRange(caret - 1, caret, '') == previous;
    if (insertedNewline) {
      segment.controller.continueListLine();
      segment.controller.continueQuoteLine();
    }
    if ('\n'.allMatches(current).length != '\n'.allMatches(previous).length) {
      _renumberAllLists();
    }
  }

  /// Rapikan nomor daftar lintas segmen, sehingga daftar yang terpotong
  /// lampiran/referensi tetap berurutan.
  void _renumberAllLists() {
    final counters = <int>[];
    final lastOrdered = <bool>[];
    for (final s in _segments) {
      s.controller.renumberNumberedLists(
        counters: counters,
        lastOrdered: lastOrdered,
      );
      s.previous = s.controller.text;
    }
  }

  /// Tampilan baca: baris kutipan dirender sebagai blok bergaris tepi,
  /// sisanya sebagai teks berformat biasa. Lampiran tampil di posisinya.
  Widget _readOnlyBody(BuildContext context) {
    final text = body.text;
    final base = AppText.body14.copyWith(
      height: 1.5,
      color: AppTokens.textOf(context),
    );
    if (text.trim().isEmpty && attachments.isEmpty && references.isEmpty) {
      return Text(
        'Belum ada isi catatan.',
        style: base.copyWith(color: AppTokens.textFaint),
      );
    }
    final quoteBase = noteQuoteStyle(base);
    final anchored = <int, List<Widget>>{};
    final trailing = <Widget>[];
    final leading = <Widget>[];
    for (final a in attachments) {
      final pos = a.position.value;
      final tile = _attachmentTile(a);
      if (pos == null) {
        trailing.add(tile);
      } else if (pos == 0) {
        leading.add(tile);
      } else {
        anchored.putIfAbsent(pos.clamp(0, text.length), () => []).add(tile);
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
      } else if (pos == 0) {
        leading.add(card);
      } else {
        anchored.putIfAbsent(pos.clamp(0, text.length), () => []).add(card);
      }
    }
    final positions = anchored.keys.toList()..sort();
    final emitted = <int>{};
    List<Widget> cardsUpTo(int limit) {
      final out = <Widget>[];
      for (final pos in positions) {
        if (pos > limit || emitted.contains(pos)) continue;
        emitted.add(pos);
        out.addAll(anchored[pos]!);
      }
      return out;
    }

    bool isQuote(int line) =>
        line < body.quoteLines.length && body.quoteLines[line];
    final lines = text.split('\n');

    /// Satu baris mode baca. Baris daftar memakai layout baris yang sama
    /// dengan mode edit, jadi menjorok level, parit penanda, dan indentasi
    /// teks yang turun tidak berubah saat beralih ke tampilan baca.
    Widget lineWidget(int lineIndex, int start, int end, TextStyle style) =>
        noteLineView(
          source: text,
          formats: body.formats,
          line: lines[lineIndex],
          style: style,
          start: start,
          end: end,
        );

    final blocks = <Widget>[...leading];
    var index = 0;
    var offset = 0;
    while (index < lines.length) {
      if (isQuote(index)) {
        final rows = <Widget>[];
        while (index < lines.length && isQuote(index)) {
          final start = offset;
          final end = offset + lines[index].length;
          rows.add(lineWidget(index, start, end, quoteBase));
          final lineEnd = offset + lines[index].length;
          offset += lines[index].length + 1;
          index++;
          if (positions.any(
            (pos) => !emitted.contains(pos) && pos <= lineEnd,
          )) {
            break;
          }
        }
        blocks.add(NoteQuoteBlock(children: rows));
        blocks.addAll(cardsUpTo(offset - 1));
      } else if (parseNoteListLine(lines[index]) != null) {
        // Baris daftar butir/bernomor dirender sendiri agar penanda punya
        // parit dan teks panjang turun sejajar dengan isi barisnya.
        final start = offset;
        final lineEnd = offset + lines[index].length;
        blocks.add(lineWidget(index, start, lineEnd, base));
        offset += lines[index].length + 1;
        index++;
        blocks.addAll(cardsUpTo(lineEnd));
      } else {
        // Baris biasa berurutan digabung jadi satu blok teks supaya bisa
        // dipilih lintas baris seperti sebelumnya.
        final start = offset;
        final align = noteAlignmentAt(body.formats, offset);
        while (index < lines.length &&
            !isQuote(index) &&
            parseNoteListLine(lines[index]) == null &&
            noteAlignmentAt(body.formats, offset) == align) {
          final lineEnd = offset + lines[index].length;
          offset += lines[index].length + 1;
          index++;
          if (positions.any(
            (pos) => !emitted.contains(pos) && pos <= lineEnd,
          )) {
            break;
          }
        }
        final end = (offset - 1).clamp(start, text.length);
        blocks.add(
          SelectableText.rich(
            noteTextSpan(
              text: text,
              formats: body.formats,
              base: base,
              start: start,
              end: end,
            ),
            textAlign: noteTextAlignOf(align),
          ),
        );
        blocks.addAll(cardsUpTo(offset - 1));
      }
    }
    blocks.addAll(cardsUpTo(text.length));

    blocks.addAll(trailing);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
  }

  Widget _attachmentTile(AttachmentsCompanion a) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppTokens.space4),
    child: _AttachmentCard(
      attachment: a,
      readOnly: true,
      onRemove: () {},
      onTap: _openAttachment,
    ),
  );

  /// Kolom isian dan kartu lampiran berselang-seling sesuai posisi batas segmen.
  List<Widget> _editBody(BuildContext context) {
    final style = AppText.body14.copyWith(
      height: 1.5,
      color: AppTokens.textOf(context),
    );
    final hintStyle = AppText.body14.copyWith(color: AppTokens.textFaint);
    return [
      for (final a in attachments)
        if (a.position.value == 0)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.space8),
            child: _AttachmentCard(
              attachment: a,
              onRemove: () => _removeAttachment(a),
              onTap: _openAttachment,
            ),
          ),
      for (final r in references)
        if (r.position.value == 0)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.space8),
            child: NoteReferenceCard(
              reference: NoteReferenceRow(
                id: 0,
                noteId: r.noteId.value,
                startVerseId: r.startVerseId.value,
                endVerseId: r.endVerseId.value,
                position: r.position.value,
              ),
              onRemove: () => _removeReference(r),
            ),
          ),
      for (var i = 0; i < _segments.length; i++) ...[
        _QuoteTextField(
          fieldKey: i == 0 ? const Key('note-body') : Key('note-body-$i'),
          controller: _segments[i].controller,
          focusNode: _segments[i].focus,
          onChanged: (_) => _onSegmentChanged(_segments[i]),
          style: style,
          hintStyle: hintStyle,
          hint: i == 0 ? 'Tulis renungan…' : null,
          minLines: i == _segments.length - 1 ? 4 : 1,
        ),
        for (final a in _segments[i].attachments)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.space8),
            child: _AttachmentCard(
              attachment: a,
              onRemove: () => _removeAttachment(a),
              onTap: _openAttachment,
            ),
          ),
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
              onRemove: () => _removeReference(r),
            ),
          ),
      ],
    ];
  }

  /// Panel format teks: pratinjau langsung, jenis huruf, ukuran, perataan,
  /// dan palet warna. Pilihan aktif ditandai agar terasa responsif.
  Future<void> _openTypography() async {
    // Semua perubahan dari panel format dicatat sebagai satu langkah undo.
    final before = _capture();
    final beforeFormats = _formatFingerprint(before.formats);
    final active = _activeSegment.controller;
    final initial = active.formatAtSelection();
    var family = initial?.fontFamily;
    var size = initial?.fontSize ?? 14.0;
    var color = initial?.color;
    var align = initial?.textAlign;
    // Perataan berlaku untuk seluruh catatan, jadi semua segmen diubah.
    void setAlign(String? value) {
      for (final s in _segments) {
        s.controller.setTextAlign(value);
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radiusLg),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        child: StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final previewStyle = AppText.body14.copyWith(
              height: 1.4,
              fontSize: size,
              color: color ?? AppTokens.textOf(sheetContext),
              fontFamily: _fontFamilyOf(family),
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.space20,
                AppTokens.space8,
                AppTokens.space20,
                AppTokens.space24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTokens.borderOf(sheetContext),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Format teks',
                          style: AppText.appBar.copyWith(
                            fontSize: AppTokens.fs16,
                            color: AppTokens.textOf(sheetContext),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        tooltip: 'Tutup',
                        icon: Icon(
                          Icons.close,
                          size: 20,
                          color: AppTokens.textSoft,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Jenis huruf, ukuran, dan warna berlaku pada teks '
                    'terpilih. Perataan berlaku untuk seluruh catatan.',
                    style: AppText.meta11,
                  ),
                  const SizedBox(height: AppTokens.space16),
                  Container(
                    padding: const EdgeInsets.all(AppTokens.space12),
                    decoration: BoxDecoration(
                      color: AppTokens.bgOf(sheetContext),
                      borderRadius: BorderRadius.circular(AppTokens.radius10),
                      border: Border.all(
                        color: AppTokens.borderOf(sheetContext),
                      ),
                    ),
                    child: Text(
                      'Contoh teks catatan',
                      style: previewStyle,
                      textAlign: noteTextAlignOf(align),
                    ),
                  ),
                  const SizedBox(height: AppTokens.space20),
                  const _SheetLabel('Jenis huruf'),
                  Wrap(
                    spacing: AppTokens.space8,
                    runSpacing: AppTokens.space8,
                    children: [
                      _SegmentedOption(
                        key: const Key('note-family-default'),
                        label: 'Bawaan',
                        selected: family == null,
                        onTap: () {
                          setSheetState(() => family = null);
                          active.setFontFamily(null);
                        },
                      ),
                      _SegmentedOption(
                        key: const Key('note-family-serif'),
                        label: 'Serif',
                        fontFamily: 'serif',
                        selected: family == 'serif',
                        onTap: () {
                          setSheetState(() => family = 'serif');
                          active.setFontFamily('serif');
                        },
                      ),
                      _SegmentedOption(
                        key: const Key('note-family-mono'),
                        label: 'Mono',
                        fontFamily: 'monospace',
                        selected: family == 'mono',
                        onTap: () {
                          setSheetState(() => family = 'mono');
                          active.setFontFamily('mono');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space20),
                  Row(
                    children: [
                      const _SheetLabel('Ukuran'),
                      const Spacer(),
                      Text(
                        '${size.toInt()} pt',
                        style: AppText.meta11.copyWith(
                          color: AppTokens.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(sheetContext).copyWith(
                      trackHeight: 3,
                      activeTrackColor: AppTokens.primary,
                      inactiveTrackColor: AppTokens.borderOf(sheetContext),
                      thumbColor: AppTokens.primary,
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 18,
                      ),
                    ),
                    child: Slider(
                      value: noteFontSizes
                          .indexOf(size)
                          .clamp(0, noteFontSizes.length - 1)
                          .toDouble(),
                      min: 0,
                      max: (noteFontSizes.length - 1).toDouble(),
                      divisions: noteFontSizes.length - 1,
                      label: '${size.toInt()} pt',
                      onChanged: (value) {
                        final next = noteFontSizes[value.round()];
                        setSheetState(() => size = next);
                        active.setFontSize(next);
                      },
                    ),
                  ),
                  const SizedBox(height: AppTokens.space12),
                  const _SheetLabel('Perataan'),
                  Row(
                    children: [
                      Expanded(
                        child: _SegmentedOption(
                          key: const Key('note-align-left'),
                          icon: Icons.format_align_left,
                          tooltip: 'Rata kiri',
                          selected: align == null,
                          onTap: () {
                            setSheetState(() => align = null);
                            setAlign(null);
                          },
                        ),
                      ),
                      const SizedBox(width: AppTokens.space8),
                      Expanded(
                        child: _SegmentedOption(
                          key: const Key('note-align-center'),
                          icon: Icons.format_align_center,
                          tooltip: 'Rata tengah',
                          selected: align == 'center',
                          onTap: () {
                            setSheetState(() => align = 'center');
                            setAlign('center');
                          },
                        ),
                      ),
                      const SizedBox(width: AppTokens.space8),
                      Expanded(
                        child: _SegmentedOption(
                          key: const Key('note-align-right'),
                          icon: Icons.format_align_right,
                          tooltip: 'Rata kanan',
                          selected: align == 'right',
                          onTap: () {
                            setSheetState(() => align = 'right');
                            setAlign('right');
                          },
                        ),
                      ),
                      const SizedBox(width: AppTokens.space8),
                      Expanded(
                        child: _SegmentedOption(
                          key: const Key('note-align-justify'),
                          icon: Icons.format_align_justify,
                          tooltip: 'Rata kanan-kiri',
                          selected: align == 'justify',
                          onTap: () {
                            setSheetState(() => align = 'justify');
                            setAlign('justify');
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space20),
                  const _SheetLabel('Warna'),
                  Wrap(
                    spacing: AppTokens.space10,
                    runSpacing: AppTokens.space10,
                    children: [
                      _ColorSwatch(
                        key: const Key('note-color-default'),
                        label: 'Bawaan',
                        color: AppTokens.textOf(sheetContext),
                        selected: color == null,
                        onTap: () {
                          setSheetState(() => color = null);
                          active.setColor(null);
                        },
                      ),
                      for (final c in _noteColors)
                        _ColorSwatch(
                          key: Key('note-color-${c.name}'),
                          label: c.label,
                          color: c.color,
                          selected: color == c.color,
                          onTap: () {
                            setSheetState(() => color = c.color);
                            active.setColor(c.color);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space24),
                  GestureDetector(
                    onTap: () => Navigator.of(sheetContext).pop(),
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTokens.primary,
                        borderRadius: BorderRadius.circular(AppTokens.radius10),
                      ),
                      child: Text(
                        'Selesai',
                        style: AppText.buttonSm.copyWith(
                          color: Colors.white,
                          fontSize: AppTokens.fs14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (!mounted) return;
    final after = _capture();
    if (_formatFingerprint(after.formats) != beforeFormats) {
      _commitTyping();
      _pushUndo(before);
      _stable = after;
      _lastTitle = title.text;
      _historyRevision.value++;
    }
  }

  Future<void> _insertReference() async {
    // Posisi dihitung sebelum sheet dibuka supaya fokus kursor tidak hilang.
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

    final picked = await pickReferenceForNote(context);
    if (picked == null || !mounted) return;

    _beginEdit();
    setState(() {
      _insertBlankLine(segment, anchor);
      _mergeSegments();
      references.add(
        NoteReferencesCompanion.insert(
          noteId: widget.noteId ?? 0,
          startVerseId: picked.startVerseId,
          endVerseId: Value(picked.endVerseId),
          position: Value(anchor),
        ),
      );
      _rebuildSegments();
      _renumberAllLists();
    });
    _endEdit();
  }

  Future<void> _openReference(int startVerseId, int? endVerseId) async {
    final bible = AppScope.of(context).bible;
    final start = startVerseId % 1000;
    // `openVerse` juga meminta daftar ayat menggulir ke ayat awal di puncak.
    await bible.openVerse(
      startVerseId ~/ 1000000,
      (startVerseId % 1000000) ~/ 1000,
      start,
    );
    bible.rangeStart = start;
    bible.rangeEnd = (endVerseId ?? startVerseId) % 1000;
    if (mounted) context.go('/baca');
  }

  Future<void> _pickAttachment() async {
    // Lampiran masuk di akhir baris tempat kursor berada.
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
    final kind = await showAttachmentKind(context);
    if (kind == null || !mounted) return;
    final a = await showAttachmentSheet(context, kind);
    if (a != null && mounted) {
      _beginEdit();
      setState(() {
        _insertBlankLine(segment, anchor);
        _mergeSegments();
        attachments.add(a.copyWith(position: Value(anchor)));
        _rebuildSegments();
        _renumberAllLists();
      });
      _endEdit();
    }
  }

  Future<void> _openAttachment(AttachmentsCompanion a) async {
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final key = a.storageKey.value;
    switch (a.kind.value) {
      case 'video':
        await showVideoSheet(
          context,
          storageKey: key,
          durationMs: a.durationMs.value,
          mime: _mediaMime(key, video: true),
        );
      case 'voice':
        await scope.audio.toggleKey(key, mime: _mediaMime(key, video: false));
        if (scope.audio.error != null) {
          messenger.showSnackBar(SnackBar(content: Text(scope.audio.error!)));
        }
      default:
        final bytes = await scope.storage.readFile(key);
        if (bytes == null) {
          messenger.showSnackBar(
            const SnackBar(content: Text('File foto tidak ditemukan.')),
          );
          return;
        }
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (_) =>
              Dialog(clipBehavior: Clip.antiAlias, child: Image.memory(bytes)),
        );
    }
  }
}

String? _fontFamilyOf(String? family) => switch (family) {
  'serif' => 'serif',
  'mono' => 'monospace',
  _ => null,
};

/// Format yang mengenai potongan teks `start..end`, digeser ke offset lokal.
List<NoteFormat> _sliceFormats(List<NoteFormat> formats, int start, int end) =>
    [
      for (final f in formats)
        if (f.start.clamp(start, end) < f.end.clamp(start, end))
          NoteFormat(
            f.start.clamp(start, end) - start,
            f.end.clamp(start, end) - start,
            f.mask,
            fontSize: f.fontSize,
            color: f.color,
            fontFamily: f.fontFamily,
            textAlign: f.textAlign,
          ),
    ];

/// Keadaan editor pada satu titik waktu untuk undo/redo.
class _EditorSnapshot {
  const _EditorSnapshot({
    required this.title,
    required this.text,
    required this.formats,
    required this.quoteLines,
    required this.attachments,
    required this.references,
    required this.tags,
    required this.activeIndex,
    required this.caret,
    required this.titleFocused,
    required this.titleSelection,
  });

  final String title;
  final String text;
  final List<NoteFormat> formats;
  final List<bool> quoteLines;
  final List<AttachmentsCompanion> attachments;
  final List<NoteReferencesCompanion> references;
  final List<TagRow> tags;
  final int activeIndex;
  final int caret;
  final bool titleFocused;
  final TextSelection titleSelection;

  /// Perkiraan kasar untuk membatasi total memori riwayat.
  int get estimatedBytes =>
      title.length +
      text.length +
      formats.length * 32 +
      quoteLines.length +
      attachments.length * 64 +
      references.length * 48 +
      tags.length * 32;
}

/// Satu potongan isi catatan selama mengedit.
///
/// Lampiran menjadi batas antarpotongan, jadi tiap potongan punya kolom
/// isian sendiri dan kartu lampiran tampil tepat setelahnya.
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

  /// Baris baru dipasang lagi setelah potongan ini saat digabung.
  final bool separator;
  String previous;
}

/// Palet warna teks catatan.
const _noteColors = <({String name, String label, Color color})>[
  (name: 'red', label: 'Merah', color: Color(0xFFC62828)),
  (name: 'orange', label: 'Oranye', color: Color(0xFFEF6C00)),
  (name: 'amber', label: 'Kuning', color: Color(0xFFF9A825)),
  (name: 'green', label: 'Hijau', color: Color(0xFF2E7D32)),
  (name: 'teal', label: 'Hijau laut', color: Color(0xFF00897B)),
  (name: 'blue', label: 'Biru', color: Color(0xFF1565C0)),
  (name: 'indigo', label: 'Indigo', color: Color(0xFF3949AB)),
  (name: 'purple', label: 'Ungu', color: Color(0xFF6A1B9A)),
  (name: 'pink', label: 'Merah muda', color: Color(0xFFD81B60)),
];

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space8),
      child: Text(
        text.toUpperCase(),
        style: AppText.meta10.copyWith(
          fontSize: AppTokens.fs10,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
          color: AppTokens.textSoft,
        ),
      ),
    );
  }
}

/// Tombol pilihan tunggal dengan status aktif yang jelas.
class _SegmentedOption extends StatelessWidget {
  const _SegmentedOption({
    super.key,
    this.label,
    this.icon,
    this.tooltip,
    this.fontFamily,
    required this.selected,
    required this.onTap,
  });

  final String? label;
  final IconData? icon;
  final String? tooltip;
  final String? fontFamily;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : AppTokens.textOf(context);
    return Tooltip(
      message: tooltip ?? label ?? '',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.radius10),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? AppTokens.primary
                  : AppTokens.surfaceOf(context),
              borderRadius: BorderRadius.circular(AppTokens.radius10),
              border: Border.all(
                color: selected
                    ? AppTokens.primary
                    : AppTokens.borderOf(context),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) Icon(icon, size: 20, color: foreground),
                if (icon != null && label != null)
                  const SizedBox(width: AppTokens.space6),
                if (label != null)
                  Text(
                    label!,
                    style: TextStyle(
                      fontFamily: fontFamily ?? AppTokens.fontFamily,
                      fontSize: AppTokens.fs13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: foreground,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lingkaran warna dengan tanda centang saat dipilih.
class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : AppTokens.text;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? AppTokens.primary
                    : AppTokens.borderOf(context),
                width: selected ? 2 : 1,
              ),
            ),
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              child: selected
                  ? Icon(Icons.check, size: 18, color: onColor)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol undo/redo di app bar; redup saat riwayat kosong.
class _HistoryButton extends StatelessWidget {
  const _HistoryButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: SizedBox(
          width: 32,
          height: 36,
          child: Icon(
            icon,
            size: 20,
            color: onTap == null ? Colors.white38 : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    super.key,
    required this.onTap,
    required this.tooltip,
    this.icon,
    this.label,
    this.color,
  });

  final VoidCallback? onTap;
  final String tooltip;
  final IconData? icon;
  final String? label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          // Jangan ambil fokus: kursor isian harus tetap di tempatnya.
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: icon != null
                  ? Icon(
                      icon,
                      size: 20,
                      color: onTap == null
                          ? AppTokens.textFaint
                          : color ?? AppTokens.textOf(context),
                    )
                  : Text(
                      label!,
                      style: TextStyle(
                        fontFamily: AppTokens.fontFamily,
                        fontSize: AppTokens.fs15,
                        fontWeight: FontWeight.w600,
                        color: onTap == null
                            ? AppTokens.textFaint
                            : color ?? AppTokens.textOf(context),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.controller,
    required this.onBold,
    required this.onItalic,
    required this.onUnderline,
    required this.onBullets,
    required this.onNumbers,
    required this.onIndent,
    required this.onOutdent,
    required this.onQuote,
    required this.onTypography,
    required this.onAttach,
    required this.onReference,
  });

  final NoteTextController controller;
  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onUnderline;
  final VoidCallback onBullets;
  final VoidCallback onNumbers;
  final VoidCallback onIndent;
  final VoidCallback onOutdent;
  final VoidCallback onQuote;
  final VoidCallback onTypography;
  final VoidCallback onAttach;
  final VoidCallback onReference;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) =>
          _build(context, hasNoteListLine(controller.text)),
    );
  }

  Widget _build(BuildContext context, bool listActive) {
    return Container(
      height: AppTokens.toolbarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        border: Border(
          top: BorderSide(color: AppTokens.borderOf(context)),
          bottom: BorderSide(color: AppTokens.borderOf(context)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  // Saat daftar aktif, tombol level ditaruh paling kiri agar
                  // langsung terjangkau di layar ponsel (tanpa Tab).
                  if (listActive) ...[
                    _ToolbarButton(
                      icon: Icons.format_indent_increase,
                      tooltip: 'Majukan level daftar',
                      onTap: onIndent,
                    ),
                    const SizedBox(width: AppTokens.space2),
                    _ToolbarButton(
                      icon: Icons.format_indent_decrease,
                      tooltip: 'Mundurkan level daftar',
                      onTap: onOutdent,
                    ),
                    const _ToolbarDivider(),
                  ],
                  _ToolbarButton(
                    icon: Icons.format_bold,
                    tooltip: 'Tebal',
                    onTap: onBold,
                  ),
                  const SizedBox(width: AppTokens.space2),
                  _ToolbarButton(
                    icon: Icons.format_italic,
                    tooltip: 'Miring',
                    onTap: onItalic,
                  ),
                  const SizedBox(width: AppTokens.space2),
                  _ToolbarButton(
                    icon: Icons.format_underlined,
                    tooltip: 'Garis bawah',
                    onTap: onUnderline,
                  ),
                  const _ToolbarDivider(),
                  _ToolbarButton(
                    icon: Icons.format_list_bulleted,
                    tooltip: 'Daftar butir',
                    onTap: onBullets,
                  ),
                  const SizedBox(width: AppTokens.space2),
                  _ToolbarButton(
                    icon: Icons.format_list_numbered,
                    tooltip: 'Daftar bernomor',
                    onTap: onNumbers,
                  ),
                  const SizedBox(width: AppTokens.space2),
                  _ToolbarButton(
                    icon: Icons.format_quote,
                    tooltip: 'Kutipan',
                    color: AppTokens.primary,
                    onTap: onQuote,
                  ),
                  const _ToolbarDivider(),
                  _ToolbarButton(
                    label: 'Aa',
                    tooltip: 'Format teks',
                    onTap: onTypography,
                  ),
                ],
              ),
            ),
          ),
          _ToolbarButton(
            key: const Key('insert-note-reference'),
            icon: Icons.menu_book_outlined,
            tooltip: 'Sisipkan ayat',
            color: AppTokens.primary,
            onTap: onReference,
          ),
          const SizedBox(width: AppTokens.space2),
          _ToolbarButton(
            icon: Icons.attach_file,
            tooltip: 'Lampiran',
            color: AppTokens.primary,
            onTap: onAttach,
          ),
        ],
      ),
    );
  }
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: AppTokens.space6),
      color: AppTokens.borderOf(context),
    );
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({
    required this.tags,
    required this.onAdd,
    required this.onRemove,
    this.readOnly = false,
  });

  final List<TagRow> tags;
  final VoidCallback onAdd;
  final ValueChanged<TagRow> onRemove;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        border: Border(bottom: BorderSide(color: AppTokens.borderOf(context))),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final t in tags) ...[
            Center(
              child: readOnly
                  ? _chip(t)
                  : GestureDetector(onTap: () => onRemove(t), child: _chip(t)),
            ),
            const SizedBox(width: AppTokens.space6),
          ],
          if (!readOnly)
            Center(
              child: GestureDetector(
                onTap: onAdd,
                child: Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space10,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTokens.surfaceOf(context),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: AppTokens.chevron),
                  ),
                  child: Text(
                    '+ Tag',
                    style: AppText.meta10.copyWith(
                      fontSize: AppTokens.fs10,
                      color: AppTokens.textSoft,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(TagRow t) => Container(
    height: 26,
    padding: const EdgeInsets.symmetric(horizontal: AppTokens.space10),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppTokens.primarySoft,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: AppTokens.border),
    ),
    child: Text(
      '#${t.name}',
      style: AppText.meta10.copyWith(
        fontSize: AppTokens.fs10,
        color: AppTokens.primary,
      ),
    ),
  );
}

/// Kolom isian catatan dengan garis tepi untuk setiap baris kutipan.
///
/// TextField hanya bisa punya satu gaya paragraf, jadi posisi baris kutipan
/// dihitung dengan TextPainter yang sama lalu digambar di sisi kiri. Bila
/// catatan memuat daftar butir/nomor, isian diserahkan ke [_LineBodyField]
/// agar penanda punya parit sendiri (teks yang turun tetap sejajar).
class _QuoteTextField extends StatefulWidget {
  const _QuoteTextField({
    this.fieldKey,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.style,
    required this.hintStyle,
    this.hint,
    this.minLines = 6,
  });

  final Key? fieldKey;
  final NoteTextController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final TextStyle style;
  final TextStyle hintStyle;
  final String? hint;
  final int minLines;

  @override
  State<_QuoteTextField> createState() => _QuoteTextFieldState();
}

class _QuoteTextFieldState extends State<_QuoteTextField> {
  static const _gutter = 10.0;

  /// Apakah tampilan sebelumnya memakai isian per baris (daftar/kutipan);
  /// dipakai memindahkan fokus saat isian berpindah mode.
  bool _wasLineMode = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        // Hanya daftar yang diedit per baris. Kutipan tetap memakai satu
        // kolom isian supaya kursor tidak ikut berpindah/terlepas saat
        // tombol Kutipan ditekan.
        final lineMode = hasNoteListLine(widget.controller.text);
        if (_wasLineMode && !lineMode) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.focusNode.requestFocus();
          });
        }
        final switchedToLineMode = lineMode && !_wasLineMode;
        _wasLineMode = lineMode;
        if (lineMode) {
          return _LineBodyField(
            fieldKey: widget.fieldKey,
            controller: widget.controller,
            focusNode: widget.focusNode,
            style: widget.style,
            hintStyle: widget.hintStyle,
            hint: widget.hint,
            autofocusLine: switchedToLineMode,
          );
        }
        return _plainField(context);
      },
    );
  }

  Widget _plainField(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - _gutter).clamp(
          0.0,
          double.infinity,
        );
        final painter = TextPainter(
          text: widget.controller.buildTextSpan(
            context: context,
            style: widget.style,
            withComposing: false,
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: null,
        )..layout(maxWidth: width);
        final bands = _quoteBands(
          widget.controller.text,
          widget.controller.quoteLines,
          painter,
          constraints.maxWidth,
        );
        painter.dispose();
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _QuoteBarPainter(
                    bands: bands,
                    color: AppTokens.primary,
                    background: AppTokens.primary.withValues(
                      alpha: AppTokens.isDark(context) ? 0.16 : 0.06,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: _gutter),
              child: TextField(
                key: widget.fieldKey,
                controller: widget.controller,
                focusNode: widget.focusNode,
                minLines: widget.minLines,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                cursorColor: AppTokens.primary,
                textAlign: noteTextAlignOf(
                  noteAlignmentAt(widget.controller.formats, 0),
                ),
                onChanged: widget.onChanged,
                style: widget.style,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: widget.hint,
                  hintStyle: widget.hintStyle,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Kotak latar + garis tepi untuk tiap baris visual yang termasuk kutipan.
  List<Rect> _quoteBands(
    String text,
    List<bool> quoteLines,
    TextPainter painter,
    double width,
  ) {
    final bands = <Rect>[];
    if (text.isEmpty || !quoteLines.any((q) => q)) return bands;
    var top = 0.0;
    var lineIndex = 0;
    var countedUpTo = 0;
    for (final line in painter.computeLineMetrics()) {
      final position = painter.getPositionForOffset(
        Offset(0, top + line.height / 2),
      );
      final offset = position.offset.clamp(0, text.length);
      for (var i = countedUpTo; i < offset; i++) {
        if (text[i] == '\n') lineIndex++;
      }
      countedUpTo = math.max(countedUpTo, offset);
      if (lineIndex < quoteLines.length && quoteLines[lineIndex]) {
        bands.add(Rect.fromLTWH(0, top, width, line.height));
      }
      top += line.height;
    }
    return bands;
  }
}

/// Satu baris isian di dalam daftar butir/bernomor.
class _ListLineField {
  _ListLineField() : controller = NoteTextController(), focus = FocusNode();

  final NoteTextController controller;
  final FocusNode focus;

  /// Penanda baris dan status kutipan mengubah susunan widget di sekitarnya
  /// (parit penanda, blok kutipan). Kunci global menjaga kolom isian tetap
  /// elemen yang sama, sehingga fokus dan koneksi keyboard tidak terlepas
  /// saat baris masuk/keluar daftar atau kutipan.
  final anchor = GlobalKey();

  /// Menjorok + penanda (`  • `, `  2. `); kosong untuk baris biasa.
  String prefix = '';
  bool quote = false;
}

/// Isian catatan berbasis baris untuk daftar butir/bernomor.
///
/// TextField Flutter tidak punya indentasi paragraf, jadi setiap baris
/// logis punya kolom isian sendiri di samping parit penanda. Dengan begitu
/// teks yang panjang turun tepat di kolom teksnya (hanging indent) dan
/// level bertingkat bisa diatur lewat Tab/Shift+Tab atau tombol toolbar.
class _LineBodyField extends StatefulWidget {
  const _LineBodyField({
    this.fieldKey,
    required this.controller,
    required this.focusNode,
    required this.style,
    required this.hintStyle,
    this.hint,
    this.autofocusLine = false,
  });

  final Key? fieldKey;
  final NoteTextController controller;
  final FocusNode focusNode;
  final TextStyle style;
  final TextStyle hintStyle;
  final String? hint;

  /// Fokuskan baris kursor setelah tampilan daftar muncul dari mode biasa.
  final bool autofocusLine;

  @override
  State<_LineBodyField> createState() => _LineBodyFieldState();
}

class _LineBodyFieldState extends State<_LineBodyField> {
  final _lines = <_ListLineField>[];

  /// Isi baris sebelum perubahan terakhir; dipakai menaikkan huruf pertama
  /// butir/nomor hanya saat baris mulai diisi.
  final _lastText = <_ListLineField, String>{};

  /// Mencegah perubahan yang kita tulis sendiri dianggap perubahan luar.
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _syncFromController(notify: false);
    // Lanjutkan menulis di baris tempat kursor segmen berada.
    if (widget.autofocusLine) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final index = _lineIndexAt(widget.controller.selection.baseOffset);
        if (index >= 0) _lines[index].focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant _LineBodyField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _syncFromController(notify: false);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    for (final line in _lines) {
      line.controller.dispose();
      line.focus.dispose();
    }
    super.dispose();
  }

  void _runInternal(VoidCallback action) {
    final previous = _syncing;
    _syncing = true;
    try {
      action();
    } finally {
      _syncing = previous;
    }
  }

  _ListLineField _createLine({int? index}) {
    final line = _ListLineField();
    line.controller.addListener(() => _onLineChanged(line));
    line.focus.addListener(() {
      if (line.focus.hasFocus) _syncSegmentSelection(line);
    });
    if (index == null) {
      _lines.add(line);
    } else {
      _lines.insert(index, line);
    }
    return line;
  }

  int _lineStartAt(int index) {
    var offset = 0;
    for (var i = 0; i < index && i < _lines.length; i++) {
      offset += _lines[i].prefix.length + _lines[i].controller.text.length + 1;
    }
    return offset;
  }

  int _lineIndexAt(int offset) {
    if (_lines.isEmpty) return -1;
    var start = 0;
    for (var i = 0; i < _lines.length; i++) {
      final end =
          start + _lines[i].prefix.length + _lines[i].controller.text.length;
      if (offset <= end || i == _lines.length - 1) return i;
      start = end + 1;
    }
    return _lines.length - 1;
  }

  /// Susun ulang baris dari teks segmen (perubahan luar: toolbar, simpan).
  void _syncFromController({bool notify = true}) {
    final raw = widget.controller.text;
    final pieces = raw.split('\n');
    final quotes = widget.controller.quoteLines;
    var offset = 0;
    for (var i = 0; i < pieces.length; i++) {
      final piece = pieces[i];
      final info = parseNoteListLine(piece);
      final prefix = info?.prefix ?? '';
      final content = info?.content ?? piece;
      final line = i < _lines.length ? _lines[i] : _createLine();
      if (line.controller.text != content) {
        _runInternal(() {
          final caret = line.controller.selection.isValid
              ? line.controller.selection.baseOffset
              : content.length;
          line.controller.value = TextEditingValue(
            text: content,
            selection: TextSelection.collapsed(
              offset: caret.clamp(0, content.length),
            ),
          );
        });
      }
      line.controller.formats = _sliceFormats(
        widget.controller.formats,
        offset + prefix.length,
        offset + piece.length,
      );
      line.prefix = prefix;
      line.quote = i < quotes.length && quotes[i];
      offset += piece.length + 1;
    }
    while (_lines.length > pieces.length) {
      final extra = _lines.removeLast();
      extra.controller.dispose();
      extra.focus.dispose();
    }
    _applySegmentSelection();
    if (notify && mounted) setState(() {});
  }

  /// Tulis perubahan baris kembali ke teks segmen (sumber simpan/format).
  void _pushToSegment() {
    final text = StringBuffer();
    final formats = <NoteFormat>[];
    final quotes = <bool>[];
    var offset = 0;
    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      final start = offset + line.prefix.length;
      if (i > 0) text.write('\n');
      text.write(line.prefix);
      text.write(line.controller.text);
      for (final f in line.controller.formats) {
        formats.add(
          NoteFormat(
            start + f.start,
            start + f.end,
            f.mask,
            fontSize: f.fontSize,
            color: f.color,
            fontFamily: f.fontFamily,
            textAlign: f.textAlign,
          ),
        );
      }
      quotes.add(line.quote);
      offset = start + line.controller.text.length + 1;
    }
    final merged = text.toString();
    final selection = widget.controller.selection;
    // Pilihan segmen bisa masih menunjuk offset baris lama (mis. sesudah
    // menutup daftar). Selalu bawa ke dalam teks baru supaya kursor tidak
    // hilang saat tampilan berpindah dari mode baris ke mode biasa.
    final safeSelection = selection.isValid
        ? TextSelection(
            baseOffset: selection.baseOffset.clamp(0, merged.length),
            extentOffset: selection.extentOffset.clamp(0, merged.length),
            affinity: selection.affinity,
            isDirectional: selection.isDirectional,
          )
        : TextSelection.collapsed(offset: merged.length);
    _runInternal(() {
      widget.controller.value = TextEditingValue(
        text: merged,
        selection: safeSelection,
      );
      widget.controller.formats = formats;
      widget.controller.quoteLines = quotes;
    });
    for (final line in _lines) {
      _lastText[line] = line.controller.text;
    }
  }

  /// Selaraskan pilihan segmen dengan kursor salah satu baris.
  void _syncSegmentSelection(_ListLineField line) {
    final index = _lines.indexOf(line);
    if (index < 0) return;
    final selection = line.controller.selection;
    if (!selection.isValid) return;
    final start = _lineStartAt(index) + line.prefix.length;
    final limit = widget.controller.text.length;
    final next = TextSelection(
      baseOffset: (start + selection.baseOffset).clamp(0, limit),
      extentOffset: (start + selection.extentOffset).clamp(0, limit),
    );
    if (widget.controller.selection == next) return;
    _runInternal(() => widget.controller.selection = next);
  }

  /// Terapkan pilihan segmen (mis. setelah toolbar) ke baris yang tepat.
  void _applySegmentSelection() {
    final selection = widget.controller.selection;
    if (!selection.isValid || _lines.isEmpty) return;
    final index = _lineIndexAt(selection.baseOffset);
    if (index < 0) return;
    final line = _lines[index];
    final start = _lineStartAt(index) + line.prefix.length;
    final length = line.controller.text.length;
    final next = TextSelection(
      baseOffset: (selection.baseOffset - start).clamp(0, length),
      extentOffset: (selection.extentOffset - start).clamp(0, length),
    );
    if (line.controller.selection == next) return;
    _runInternal(() => line.controller.selection = next);
  }

  void _onControllerChanged() {
    if (_syncing || !mounted) return;
    // Teks atau penanda berubah dari luar (toolbar, penomoran ulang).
    _syncFromController();
  }

  void _onLineChanged(_ListLineField line) {
    if (_syncing) return;
    final index = _lines.indexOf(line);
    if (index < 0) return;
    if (line.controller.text.contains('\n')) {
      _splitLine(line, index);
      return;
    }
    _capitalizeListStart(line);
    _syncSegmentSelection(line);
    _pushToSegment();
  }

  /// Huruf pertama butir/nomor otomatis kapital saat baris mulai diisi.
  ///
  /// Hanya berlaku sekali di awal baris, jadi huruf berikutnya (dan baris
  /// biasa) tetap sesuai yang diketik.
  void _capitalizeListStart(_ListLineField line) {
    final text = line.controller.text;
    final previous = _lastText[line] ?? '';
    _lastText[line] = text;
    if (line.prefix.isEmpty || text.isEmpty || previous.isNotEmpty) return;
    if (line.controller.value.composing != TextRange.empty) return;
    final first = text[0];
    final upper = first.toUpperCase();
    if (upper == first) return;
    final selection = line.controller.selection;
    _runInternal(() {
      line.controller.value = TextEditingValue(
        text: upper + text.substring(1),
        selection: selection.isValid
            ? TextSelection(
                baseOffset: selection.baseOffset.clamp(0, text.length),
                extentOffset: selection.extentOffset.clamp(0, text.length),
              )
            : TextSelection.collapsed(offset: text.length),
      );
    });
  }

  /// Enter (atau tempel multi-baris): pecah satu baris isian jadi beberapa.
  ///
  /// Baris daftar yang berisi melanjutkan penandanya; Enter pada butir kosong
  /// justru melepas penanda baris itu (daftar berakhir di situ). Aturan yang
  /// sama berlaku untuk kutipan: baris kutipan berisi melanjutkan kutipan,
  /// Enter pada baris kutipan kosong mengakhiri kutipan.
  void _splitLine(_ListLineField line, int index) {
    final content = line.controller.text;
    final caret = line.controller.selection.isValid
        ? line.controller.selection.baseOffset.clamp(0, content.length)
        : content.length;
    final beforeCaret = content.substring(0, caret);
    final caretLine = '\n'.allMatches(beforeCaret).length;
    final caretInLine = caret - (beforeCaret.lastIndexOf('\n') + 1);
    final pieces = content.split('\n');
    final hasPrefix = line.prefix.isNotEmpty;
    final exitsList = hasPrefix && pieces.first.trim().isEmpty;
    final exitsQuote = line.quote && pieces.first.trim().isEmpty;

    // Enter pada butir/kutipan kosong: penandanya dilepas, baris tetap satu
    // (tanpa menambah baris kosong baru).
    if ((exitsList || exitsQuote) && pieces.length == 2 && pieces[1].isEmpty) {
      _runInternal(() {
        if (exitsList) line.prefix = '';
        if (exitsQuote) line.quote = false;
        line.controller.value = const TextEditingValue(
          text: '',
          selection: TextSelection.collapsed(offset: 0),
        );
        // Penanda sudah dilepas; pindahkan pilihan segmen ke awal baris yang
        // sekarang menjadi baris biasa, bukan offset baris daftar yang lama.
        _syncSegmentSelection(line);
      });
      _pushToSegment();
      _runInternal(() => widget.controller.renumberNumberedLists());
      _syncFromController();
      return;
    }

    final continued = exitsList ? '' : line.prefix;
    final continuedQuote = exitsQuote ? false : line.quote;
    _runInternal(() {
      line.prefix = continued;
      line.quote = continuedQuote;
      line.controller.value = TextEditingValue(
        text: pieces.first,
        selection: TextSelection.collapsed(
          offset: caretLine == 0 ? caretInLine : pieces.first.length,
        ),
      );
      for (var k = 1; k < pieces.length; k++) {
        final inserted = _createLine(index: index + k);
        inserted.prefix = continued;
        inserted.quote = continuedQuote;
        inserted.controller.value = TextEditingValue(
          text: pieces[k],
          selection: TextSelection.collapsed(offset: pieces[k].length),
        );
      }
    });
    final target = _lines[(index + caretLine).clamp(0, _lines.length - 1)];
    target.controller.selection = TextSelection.collapsed(
      offset: caretInLine.clamp(0, target.controller.text.length),
    );
    _syncSegmentSelection(target);
    _pushToSegment();
    _runInternal(() => widget.controller.renumberNumberedLists());
    _syncFromController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) target.focus.requestFocus();
    });
  }

  /// Tab / Shift+Tab: ubah level baris daftar yang sedang disentuh.
  void _changeLevel(_ListLineField line, {required bool increase}) {
    final info = parseNoteListLine('${line.prefix}${line.controller.text}');
    if (info == null) return;
    final level = info.level + (increase ? 1 : -1);
    if (level < 0 || level > maxNoteListLevel) return;
    final caret = line.controller.selection.isValid
        ? line.controller.selection.baseOffset
        : line.controller.text.length;
    _runInternal(() {
      // Penanda ada di luar isi baris, jadi kursor tidak ikut bergeser.
      line.prefix = noteListPrefix(
        level,
        ordered: info.ordered,
        number: info.number,
      );
      line.controller.selection = TextSelection.collapsed(
        offset: caret.clamp(0, line.controller.text.length),
      );
    });
    _syncSegmentSelection(line);
    _pushToSegment();
    _runInternal(() => widget.controller.renumberNumberedLists());
    _syncFromController();
  }

  /// Backspace di awal baris: gabungkan dengan baris sebelumnya.
  void _mergeWithPrevious(int index) {
    if (index <= 0) return;
    final previous = _lines[index - 1];
    final current = _lines[index];
    final caret = previous.controller.text.length;
    _syncing = true;
    previous.controller.value = TextEditingValue(
      text: previous.controller.text + current.controller.text,
      selection: TextSelection.collapsed(offset: caret),
    );
    _syncing = false;
    _lines.removeAt(index);
    current.focus.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      current.controller.dispose();
      current.focus.dispose();
    });
    _syncSegmentSelection(previous);
    _pushToSegment();
    _runInternal(() => widget.controller.renumberNumberedLists());
    _syncFromController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) previous.focus.requestFocus();
    });
  }

  KeyEventResult _handleKey(_ListLineField line, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final index = _lines.indexOf(line);
    if (index < 0) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.tab) {
      final info = parseNoteListLine('${line.prefix}${line.controller.text}');
      if (info == null) return KeyEventResult.ignored;
      _changeLevel(line, increase: !HardwareKeyboard.instance.isShiftPressed);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      final selection = line.controller.selection;
      if (selection.isValid &&
          selection.isCollapsed &&
          selection.baseOffset == 0 &&
          index > 0) {
        _mergeWithPrevious(index);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      skipTraversal: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._buildBlocks(context),
          const SizedBox(height: AppTokens.space8),
        ],
      ),
    );
  }

  /// Baris kutipan berurutan digabung menjadi satu blok dengan latar dan
  /// garis tepi yang menyambung, bukan kotak terpisah per baris.
  List<Widget> _buildBlocks(BuildContext context) {
    final blocks = <Widget>[];
    var i = 0;
    while (i < _lines.length) {
      if (!_lines[i].quote) {
        blocks.add(_buildLineRow(context, i));
        i++;
        continue;
      }
      final start = i;
      while (i < _lines.length && _lines[i].quote) {
        i++;
      }
      blocks.add(
        NoteQuoteBlock(
          key: Key('quote-block-$start'),
          children: [for (var k = start; k < i; k++) _buildLineRow(context, k)],
        ),
      );
    }
    return blocks;
  }

  Widget _buildLineRow(BuildContext context, int index) {
    final line = _lines[index];
    final info = parseNoteListLine('${line.prefix}${line.controller.text}');
    final isList = info != null;
    final level = info?.level ?? 0;
    final marker = info == null
        ? ''
        : info.ordered
        ? '${info.number}.'
        : noteBulletMarker;
    final baseStyle = line.quote ? noteQuoteStyle(widget.style) : widget.style;
    final textField = Focus(
      key: line.anchor,
      onKeyEvent: (_, event) => _handleKey(line, event),
      child: TextField(
        key: index == 0 ? widget.fieldKey : Key('note-body-$index'),
        controller: line.controller,
        focusNode: line.focus,
        minLines: 1,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        cursorColor: AppTokens.primary,
        // Huruf pertama tiap butir/nomor otomatis kapital dari keyboard.
        textCapitalization: isList
            ? TextCapitalization.sentences
            : TextCapitalization.none,
        textAlign: noteTextAlignOf(
          noteAlignmentAt(widget.controller.formats, _lineStartAt(index)),
        ),
        style: baseStyle,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: index == 0 && _lines.length == 1 ? widget.hint : null,
          hintStyle: widget.hintStyle,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space2),
      child: NoteLineLayout(
        level: isList ? level : 0,
        marker: isList ? marker : null,
        style: baseStyle,
        child: textField,
      ),
    );
  }
}

class _QuoteBarPainter extends CustomPainter {
  const _QuoteBarPainter({
    required this.bands,
    required this.color,
    required this.background,
  });

  /// Satu kotak per baris visual yang dikutip (lebar penuh area isian).
  final List<Rect> bands;
  final Color color;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final barPaint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final backgroundPaint = Paint()..color = background;
    // Baris kutipan yang bersambungan digambar sebagai satu blok: satu latar
    // membulat dan satu garis tepi kiri setinggi blok, tanpa celah antar baris.
    var i = 0;
    while (i < bands.length) {
      var top = bands[i].top;
      var bottom = bands[i].bottom;
      var right = bands[i].right;
      while (i + 1 < bands.length && bands[i + 1].top <= bottom + 0.5) {
        i++;
        bottom = bands[i].bottom;
        right = math.max(right, bands[i].right);
      }
      final rect = Rect.fromLTRB(0, top + 1, right, bottom - 1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        backgroundPaint,
      );
      canvas.drawLine(
        Offset(1.5, rect.top + 4),
        Offset(1.5, rect.bottom - 4),
        barPaint,
      );
      i++;
    }
  }

  @override
  bool shouldRepaint(_QuoteBarPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.background != background ||
      oldDelegate.bands.length != bands.length ||
      oldDelegate.bands.toString() != bands.toString();
}

class _AttachmentCard extends StatelessWidget {
  const _AttachmentCard({
    required this.attachment,
    required this.onRemove,
    required this.onTap,
    this.readOnly = false,
  });

  final AttachmentsCompanion attachment;
  final VoidCallback onRemove;
  final ValueChanged<AttachmentsCompanion> onTap;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final kind = attachment.kind.value;
    if (kind == 'voice') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _VoicePlayer(
            storageKey: attachment.storageKey.value,
            fallbackMs: attachment.durationMs.value,
          ),
          const SizedBox(height: AppTokens.space6),
          _foot(),
        ],
      );
    }
    final children = switch (kind) {
      'photo' => [
        Expanded(
          child: Container(
            height: 120,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppTokens.swatchGreen,
              borderRadius: BorderRadius.circular(AppTokens.radius10),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FutureBuilder<Uint8List?>(
                  future: AppScope.of(
                    context,
                  ).storage.readFile(attachment.storageKey.value),
                  builder: (context, snapshot) {
                    final bytes = snapshot.data;
                    if (bytes == null) return const SizedBox.shrink();
                    return Image.memory(bytes, fit: BoxFit.cover);
                  },
                ),
                Positioned(
                  left: AppTokens.space8,
                  top: AppTokens.space8,
                  child: _kindBadge('FOTO'),
                ),
              ],
            ),
          ),
        ),
      ],
      _ => [
        Expanded(
          child: Container(
            height: 120,
            decoration: BoxDecoration(
              color: AppTokens.textMuted,
              borderRadius: BorderRadius.circular(AppTokens.radius10),
            ),
            child: Stack(
              children: [
                Center(child: _playCircle(44, 12, light: true)),
                Positioned(
                  left: AppTokens.space8,
                  top: AppTokens.space8,
                  child: _kindBadge('VIDEO'),
                ),
                Positioned(
                  right: AppTokens.space10,
                  bottom: AppTokens.space8,
                  child: Text(
                    _clock(attachment.durationMs.value),
                    style: AppText.meta10.copyWith(
                      fontSize: AppTokens.fs10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    };

    return GestureDetector(
      onTap: () => onTap(attachment),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: children,
            ),
          ),
          const SizedBox(height: AppTokens.space6),
          _foot(),
        ],
      ),
    );
  }

  Widget _foot() => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              attachment.storageKey.value.split('/').last,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.meta11,
            ),
          ],
        ),
      ),
      if (!readOnly)
        GestureDetector(
          onTap: onRemove,
          child: const Icon(Icons.close, size: 14, color: AppTokens.textFaint),
        ),
    ],
  );

  Widget _kindBadge(String label) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppTokens.space6,
      vertical: AppTokens.space2,
    ),
    decoration: BoxDecoration(
      color: AppTokens.surface,
      borderRadius: BorderRadius.circular(AppTokens.radius6),
    ),
    child: Text(
      label,
      style: AppText.meta10.copyWith(
        fontSize: AppTokens.fs9,
        fontWeight: FontWeight.bold,
        color: AppTokens.primary,
      ),
    ),
  );

  Widget _playCircle(double size, double iconSize, {bool light = false}) =>
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: light
              ? Colors.white.withValues(alpha: 0.70)
              : AppTokens.primary,
        ),
        child: Icon(
          Icons.play_arrow,
          size: iconSize * 1.6,
          color: light ? AppTokens.primary : Colors.white,
        ),
      );
}

String _clock(int? ms) {
  final d = Duration(milliseconds: ms ?? 0);
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return ms == null ? '—' : '$m:$s';
}

/// Pemutar rekaman suara ringkas: putar/jeda dan geser timeline.
class _VoicePlayer extends StatefulWidget {
  const _VoicePlayer({required this.storageKey, required this.fallbackMs});

  final String storageKey;
  final int fallbackMs;

  @override
  State<_VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<_VoicePlayer> {
  double? _dragMs;
  bool _loading = false;

  String get _mime => _mediaMime(widget.storageKey, video: false);

  /// Durasi wall-clock hasil rekaman; dipakai menambal header WebM yang tak
  /// menyimpan durasi agar timeline & seek berfungsi.
  Duration get _duration => Duration(milliseconds: widget.fallbackMs);

  Future<void> _run(Future<void> Function() action) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(BuildContext context) {
    final scope = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    return _run(() async {
      await scope.audio.toggleKey(
        widget.storageKey,
        mime: _mime,
        duration: _duration,
      );
      final error = scope.audio.error;
      if (error != null && mounted) {
        messenger.showSnackBar(SnackBar(content: Text(error)));
      }
    });
  }

  Future<void> _seek(BuildContext context, double ms) {
    final store = AppScope.of(context).audio;
    return _run(() async {
      // Geser saat belum dimuat: muat dulu tanpa memutar, lalu posisikan.
      if (store.currentKey != widget.storageKey) {
        await store.loadKey(
          widget.storageKey,
          mime: _mime,
          duration: _duration,
        );
        if (store.error != null) return;
      }
      await store.seekTo(Duration(milliseconds: ms.round()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).audio;
    return Observer(
      builder: (_) {
        final active = store.currentKey == widget.storageKey;
        final recorded = Duration(milliseconds: widget.fallbackMs);
        // Durasi dari pemutar lebih akurat; rekaman wall-clock hanya cadangan
        // saat format (mis. WebM) tidak menyimpan metadata durasi.
        final realTotal = active && store.duration > Duration.zero
            ? store.duration
            : Duration.zero;
        final total = realTotal > Duration.zero ? realTotal : recorded;
        final known = total > Duration.zero;
        final maxMs = known ? total.inMilliseconds.toDouble() : 1.0;
        final posMs =
            _dragMs ??
            (active ? store.position.inMilliseconds.toDouble() : 0.0);
        final value = posMs.clamp(0.0, known ? maxMs : 0.0);
        final playing = active && store.playing;
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space12,
            vertical: AppTokens.space10,
          ),
          decoration: BoxDecoration(
            color: AppTokens.surfaceOf(context),
            borderRadius: BorderRadius.circular(AppTokens.radius10),
            border: Border.all(color: AppTokens.borderOf(context)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: _loading ? null : () => _toggle(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTokens.primary,
                      ),
                      alignment: Alignment.center,
                      child: _loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              playing ? Icons.pause : Icons.play_arrow,
                              size: 24,
                              color: Colors.white,
                            ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Rekaman suara',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.chip12,
                        ),
                        const SizedBox(height: AppTokens.space2),
                        Text(
                          '${_clock(value.round())} / '
                          '${known ? _clock(total.inMilliseconds) : '—'}',
                          style: AppText.meta11,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderThemeData(
                  trackHeight: 3,
                  activeTrackColor: AppTokens.primary,
                  inactiveTrackColor: AppTokens.borderOf(context),
                  thumbColor: AppTokens.primary,
                  overlayColor: AppTokens.primary.withValues(alpha: 0.12),
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 12,
                  ),
                ),
                child: Slider(
                  key: const Key('voice-slider'),
                  value: value,
                  max: maxMs,
                  onChanged: known && !_loading
                      ? (v) => setState(() => _dragMs = v)
                      : null,
                  onChangeEnd: known
                      ? (v) {
                          setState(() => _dragMs = null);
                          _seek(context, v);
                        }
                      : null,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _mediaMime(String key, {required bool video}) {
  final dot = key.lastIndexOf('.');
  final ext = dot == -1 ? '' : key.substring(dot + 1).toLowerCase();
  return switch (ext) {
    'mp4' || 'm4v' || 'm4a' => video ? 'video/mp4' : 'audio/mp4',
    'mov' => 'video/quicktime',
    'webm' => video ? 'video/webm' : 'audio/webm',
    'ogg' || 'oga' || 'opus' => 'audio/ogg',
    'mp3' => 'audio/mpeg',
    'wav' => 'audio/wav',
    'aac' => 'audio/aac',
    _ => video ? 'video/mp4' : 'audio/mpeg',
  };
}
