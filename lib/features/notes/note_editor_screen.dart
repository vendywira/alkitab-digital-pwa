import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/note_markup.dart';
import '../../shared/widgets/app_top_bar.dart';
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
  final tags = <TagRow>[];
  final attachments = <AttachmentsCompanion>[];
  final references = <NoteReferencesCompanion>[];
  bool loading = true;
  bool saving = false;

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
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    _disposeSegments(_segments);
    body.dispose();
    title.dispose();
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
    return Scaffold(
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
          GestureDetector(
            onTap: loading || saving
                ? null
                : editing
                ? _save
                : () => setState(() {
                    editing = true;
                    _rebuildSegments();
                  }),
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
                  _Toolbar(
                    onBold: () => _activeSegment.controller.toggleBold(),
                    onItalic: () => _activeSegment.controller.toggleItalic(),
                    onUnderline: () =>
                        _activeSegment.controller.toggleUnderline(),
                    onBullets: () => _activeSegment.controller.insertBullet(),
                    onNumbers: () => _activeSegment.controller.insertNumbered(),
                    onQuote: () => _activeSegment.controller.toggleQuote(),
                    onTypography: _openTypography,
                    onAttach: _pickAttachment,
                    onReference: _insertReference,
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
                        setState(() => tags.add(picked));
                      }
                    },
                    onRemove: (t) => setState(() => tags.remove(t)),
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
    );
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
      stops.add(_snapToLineEnd(text, a.position.value ?? text.length));
    }
    for (final r in references) {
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
            if (_snapToLineEnd(text, a.position.value ?? text.length) == end) a,
        ],
        references: [
          for (final r in references)
            if (_snapToLineEnd(text, r.position.value ?? text.length) == end) r,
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

  /// Gabungkan segmen menjadi teks lengkap, format, dan posisi lampiran.
  void _mergeSegments() {
    if (_segments.isEmpty) return;
    final text = StringBuffer();
    final formats = <NoteFormat>[];
    final quotes = <bool>[];
    final merged = <AttachmentsCompanion>[];
    final mergedRefs = <NoteReferencesCompanion>[];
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
      ..addAll(merged);
    references
      ..clear()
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
    setState(() {
      for (final s in _segments) {
        s.attachments.removeWhere((x) => identical(x, a));
      }
      _mergeSegments();
      _rebuildSegments();
    });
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
    segment.controller.syncQuoteLines(previous);
    final insertedNewline =
        current.length == previous.length + 1 &&
        caret > 0 &&
        caret <= current.length &&
        current[caret - 1] == '\n' &&
        current.replaceRange(caret - 1, caret, '') == previous;
    if (insertedNewline) {
      segment.controller.continueNumberedLine();
      segment.controller.continueQuoteLine();
    }
    if ('\n'.allMatches(current).length != '\n'.allMatches(previous).length) {
      segment.controller.renumberNumberedLists();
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
    final quoteBase = base.copyWith(
      color: AppTokens.textSoft,
      fontStyle: FontStyle.italic,
    );
    final anchored = <int, List<Widget>>{};
    final trailing = <Widget>[];
    for (final a in attachments) {
      final pos = a.position.value;
      final tile = _attachmentTile(a);
      if (pos == null) {
        trailing.add(tile);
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
    final blocks = <Widget>[];
    final lines = text.split('\n');
    var index = 0;
    var offset = 0;
    while (index < lines.length) {
      if (isQuote(index)) {
        final rows = <Widget>[];
        while (index < lines.length && isQuote(index)) {
          final start = offset;
          final end = offset + lines[index].length;
          rows.add(
            end > start
                ? SelectableText.rich(
                    noteTextSpan(
                      text: text,
                      formats: body.formats,
                      base: quoteBase,
                      start: start,
                      end: end,
                    ),
                    textAlign: _textAlignOf(
                      noteAlignmentAt(body.formats, start),
                    ),
                  )
                : const SizedBox(height: AppTokens.space8),
          );
          final lineEnd = offset + lines[index].length;
          offset += lines[index].length + 1;
          index++;
          if (positions.any(
            (pos) => !emitted.contains(pos) && pos <= lineEnd,
          )) {
            break;
          }
        }
        blocks.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: AppTokens.space4),
            padding: const EdgeInsets.only(left: AppTokens.space12),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: AppTokens.primary, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        );
        blocks.addAll(cardsUpTo(offset - 1));
      } else {
        final start = offset;
        final align = noteAlignmentAt(body.formats, offset);
        while (index < lines.length &&
            !isQuote(index) &&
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
            textAlign: _textAlignOf(align),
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
              onRemove: () => setState(() {
                _mergeSegments();
                references.remove(r);
                _rebuildSegments();
              }),
            ),
          ),
      ],
    ];
  }

  /// Panel format teks: pratinjau langsung, jenis huruf, ukuran, perataan,
  /// dan palet warna. Pilihan aktif ditandai agar terasa responsif.
  Future<void> _openTypography() async {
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
                      textAlign: _textAlignOf(align),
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
  }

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
      setState(() {
        _mergeSegments();
        attachments.add(a.copyWith(position: Value(anchor)));
        _rebuildSegments();
      });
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

TextAlign _textAlignOf(String? align) => switch (align) {
  'center' => TextAlign.center,
  'right' => TextAlign.right,
  'justify' => TextAlign.justify,
  _ => TextAlign.left,
};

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

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    super.key,
    required this.onTap,
    required this.tooltip,
    this.icon,
    this.label,
    this.color,
  });

  final VoidCallback onTap;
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
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: icon != null
                  ? Icon(
                      icon,
                      size: 20,
                      color: color ?? AppTokens.textOf(context),
                    )
                  : Text(
                      label!,
                      style: TextStyle(
                        fontFamily: AppTokens.fontFamily,
                        fontSize: AppTokens.fs15,
                        fontWeight: FontWeight.w600,
                        color: color ?? AppTokens.textOf(context),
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
    required this.onBold,
    required this.onItalic,
    required this.onUnderline,
    required this.onBullets,
    required this.onNumbers,
    required this.onQuote,
    required this.onTypography,
    required this.onAttach,
    required this.onReference,
  });

  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onUnderline;
  final VoidCallback onBullets;
  final VoidCallback onNumbers;
  final VoidCallback onQuote;
  final VoidCallback onTypography;
  final VoidCallback onAttach;
  final VoidCallback onReference;

  @override
  Widget build(BuildContext context) {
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

class _NoteRefSelection {
  const _NoteRefSelection(this.verseId, this.endVerseId);

  final int verseId;
  final int? endVerseId;
}

/// Pemilih referensi catatan: kitab, pasal, dan rentang ayat dalam pasal itu.
class _ReferenceSheet extends StatefulWidget {
  const _ReferenceSheet({required this.startVerseId});

  final int startVerseId;

  @override
  State<_ReferenceSheet> createState() => _ReferenceSheetState();
}

class _ReferenceSheetState extends State<_ReferenceSheet> {
  late int bookId = widget.startVerseId ~/ 1000000;
  late int chapter = (widget.startVerseId % 1000000) ~/ 1000;
  late int start = widget.startVerseId % 1000;
  late int end = widget.startVerseId % 1000;
  int verseCount = 0;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadVerses());
  }

  Future<void> _loadVerses() async {
    setState(() => loading = true);
    final verses = await AppScope.of(
      context,
    ).bible.db.chapterVerses(bookId, chapter);
    if (!mounted) return;
    setState(() {
      verseCount = verses.isEmpty ? 1 : verses.last.verse;
      start = start.clamp(1, verseCount);
      end = end.clamp(start, verseCount);
      loading = false;
    });
  }

  void _changeBook(int? value) {
    if (value == null) return;
    setState(() {
      bookId = value;
      chapter = 1;
      start = 1;
      end = 1;
      verseCount = 0;
    });
    _loadVerses();
  }

  void _changeChapter(int? value) {
    if (value == null) return;
    setState(() {
      chapter = value;
      start = 1;
      end = 1;
      verseCount = 0;
    });
    _loadVerses();
  }

  @override
  Widget build(BuildContext context) {
    final books = AppScope.of(context).bible.books;
    if (books.isEmpty) return const SizedBox.shrink();
    final book = books.where((b) => b.id == bookId).firstOrNull ?? books.first;
    final previewEnd = end > start ? '–$end' : '';

    return SafeArea(
      child: SingleChildScrollView(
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
                  color: AppTokens.borderOf(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Referensi catatan',
                    style: AppText.appBar.copyWith(
                      fontSize: AppTokens.fs16,
                      color: AppTokens.textOf(context),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Tutup',
                  icon: const Icon(
                    Icons.close,
                    size: 20,
                    color: AppTokens.textSoft,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space8),
            const _SheetLabel('Kitab'),
            _dropdown<int>(
              value: book.id,
              items: [for (final b in books) b.id],
              label: (id) => books.firstWhere((b) => b.id == id).name,
              onChanged: _changeBook,
            ),
            const SizedBox(height: AppTokens.space16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SheetLabel('Pasal'),
                      _dropdown<int>(
                        value: chapter.clamp(1, book.chapterCount),
                        items: [for (var i = 1; i <= book.chapterCount; i++) i],
                        label: (v) => '$v',
                        onChanged: _changeChapter,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTokens.space10),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SheetLabel('Dari ayat'),
                      _verseDropdown(
                        value: start,
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            start = value;
                            if (end < start) end = start;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTokens.space10),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SheetLabel('Sampai'),
                      _verseDropdown(
                        value: end,
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            end = value;
                            if (start > end) start = end;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space20),
            Container(
              padding: const EdgeInsets.all(AppTokens.space12),
              decoration: BoxDecoration(
                color: AppTokens.bgOf(context),
                borderRadius: BorderRadius.circular(AppTokens.radius10),
                border: Border.all(color: AppTokens.borderOf(context)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.menu_book_outlined,
                    size: 16,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(width: AppTokens.space8),
                  Expanded(
                    child: Text(
                      '${book.name} $chapter:$start$previewEnd',
                      style: AppText.body13.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppTokens.textOf(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space20),
            GestureDetector(
              onTap: loading
                  ? null
                  : () => Navigator.of(context).pop(
                      _NoteRefSelection(
                        bookId * 1000000 + chapter * 1000 + start,
                        end > start
                            ? bookId * 1000000 + chapter * 1000 + end
                            : null,
                      ),
                    ),
              child: Container(
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: loading
                      ? AppTokens.primary.withValues(alpha: 0.4)
                      : AppTokens.primary,
                  borderRadius: BorderRadius.circular(AppTokens.radius10),
                ),
                child: Text(
                  'Pakai referensi',
                  style: AppText.buttonSm.copyWith(
                    color: Colors.white,
                    fontSize: AppTokens.fs14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _verseDropdown({
    required int value,
    required ValueChanged<int?> onChanged,
  }) {
    if (loading || verseCount == 0) {
      return Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTokens.bgOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radius10),
          border: Border.all(color: AppTokens.borderOf(context)),
        ),
        child: const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return _dropdown<int>(
      value: value.clamp(1, verseCount),
      items: [for (var i = 1; i <= verseCount; i++) i],
      label: (v) => '$v',
      onChanged: onChanged,
    );
  }

  Widget _dropdown<T>({
    required T value,
    required List<T> items,
    required String Function(T) label,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space10),
      decoration: BoxDecoration(
        color: AppTokens.bgOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radius10),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      alignment: Alignment.center,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          borderRadius: BorderRadius.circular(AppTokens.radius10),
          items: [
            for (final item in items)
              DropdownMenuItem<T>(value: item, child: Text(label(item))),
          ],
          onChanged: onChanged,
        ),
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
/// dihitung dengan TextPainter yang sama lalu digambar di sisi kiri.
class _QuoteTextField extends StatelessWidget {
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

  static const _gutter = 10.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth - _gutter).clamp(
            0.0,
            double.infinity,
          );
          final painter = TextPainter(
            text: controller.buildTextSpan(
              context: context,
              style: style,
              withComposing: false,
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: null,
          )..layout(maxWidth: width);
          final bands = _quoteBands(
            controller.text,
            controller.quoteLines,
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
                  key: fieldKey,
                  controller: controller,
                  focusNode: focusNode,
                  minLines: minLines,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  cursorColor: AppTokens.primary,
                  textAlign: _textAlignOf(
                    noteAlignmentAt(controller.formats, 0),
                  ),
                  onChanged: onChanged,
                  style: style,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: hintStyle,
                  ),
                ),
              ),
            ],
          );
        },
      ),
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
    for (final band in bands) {
      final rect = Rect.fromLTRB(0, band.top + 1, band.right, band.bottom - 1);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        backgroundPaint,
      );
      canvas.drawLine(
        Offset(1.5, band.top + band.height * 0.12),
        Offset(1.5, band.bottom - band.height * 0.12),
        barPaint,
      );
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
    'ogg' || 'oga' => 'audio/ogg',
    'mp3' => 'audio/mpeg',
    'aac' => 'audio/aac',
    _ => video ? 'video/mp4' : 'audio/mpeg',
  };
}
