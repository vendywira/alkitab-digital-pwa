import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/note_markup.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../reader/highlight_store.dart';
import '../video_player/video_sheet.dart';
import 'attachment_sheet.dart';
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
  bool loading = true;
  bool saving = false;

  /// Catatan baru langsung bisa ditulis; catatan yang sudah ada dibuka
  /// dalam mode baca dan baru bisa diubah lewat tombol Edit.
  bool editing = false;
  late int verseId = widget.verseId;
  int? refEndVerseId;
  String? _lastBody;

  /// Kursor terakhir yang valid. Dipakai saat lampiran ditambahkan karena
  /// fokus kolom isian bisa hilang ketika sheet lampiran dibuka.
  int? _lastCursor;

  @override
  void initState() {
    super.initState();
    editing = widget.noteId == null;
    refEndVerseId = widget.endVerseId;
    body.addListener(_trackCursor);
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
      }
    }
    _lastBody = body.text;
    _lastCursor = body.text.length;
    if (mounted) setState(() => loading = false);
  }

  void _trackCursor() {
    final sel = body.selection;
    if (sel.isValid && sel.baseOffset >= 0) _lastCursor = sel.baseOffset;
  }

  @override
  void dispose() {
    body.removeListener(_trackCursor);
    body.dispose();
    title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = AppScope.of(context).highlights;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => saving = true);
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
    final ordered = [...attachments]
      ..sort((a, b) => _anchorOf(a).compareTo(_anchorOf(b)));
    await store.db.saveAttachments(id, [
      for (final a in ordered) a.copyWith(noteId: Value(id)),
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

  /// Label satu ayat dari daftar kitab yang sudah dimuat.
  String _verseLabel(int id) {
    final books = AppScope.of(context).bible.books;
    final order = id ~/ 1000000;
    final name = books.where((b) => b.id == order).firstOrNull?.name;
    if (name == null) return widget.reference ?? 'Ayat $id';
    return '$name ${(id % 1000000) ~/ 1000}:${id % 1000}';
  }

  /// Referensi catatan, termasuk rentang ayat bila diatur.
  String _referenceLabel() {
    final labels = <int, String>{verseId: _verseLabel(verseId)};
    if (refEndVerseId != null) {
      labels[refEndVerseId!] = _verseLabel(refEndVerseId!);
    }
    return noteReferenceLabel(labels, verseId, refEndVerseId);
  }

  Future<void> _pickReference() async {
    final picked = await showModalBottomSheet<_NoteRefSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.radiusLg),
        ),
      ),
      builder: (_) =>
          _ReferenceSheet(startVerseId: verseId, endVerseId: refEndVerseId),
    );
    if (picked == null || !mounted) return;
    setState(() {
      verseId = picked.verseId;
      refEndVerseId = picked.endVerseId;
    });
  }

  @override
  Widget build(BuildContext context) {
    final reference = _referenceLabel();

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
                  'Catatan · $reference',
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
                    _lastBody = body.text;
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
                    onBold: body.toggleBold,
                    onItalic: body.toggleItalic,
                    onUnderline: body.toggleUnderline,
                    onBullets: body.insertBullet,
                    onNumbers: body.insertNumbered,
                    onQuote: body.toggleQuote,
                    onTypography: _openTypography,
                    onAttach: _pickAttachment,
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
                            _referenceChip(context),
                            const SizedBox(height: AppTokens.space12),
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
                              _QuoteTextField(
                                controller: body,
                                onChanged: (_) => _onBodyChanged(),
                                style: AppText.body14.copyWith(
                                  height: 1.5,
                                  color: AppTokens.textOf(context),
                                ),
                                hintStyle: AppText.body14.copyWith(
                                  color: AppTokens.textFaint,
                                ),
                              )
                            else if (body.text.trim().isEmpty)
                              Text(
                                'Belum ada isi catatan.',
                                style: AppText.body14.copyWith(
                                  height: 1.5,
                                  color: AppTokens.textFaint,
                                ),
                              )
                            else
                              _readOnlyBody(context),
                            if (editing && attachments.isNotEmpty) ...[
                              const SizedBox(height: AppTokens.space12),
                              for (final a
                                  in ([...attachments]..sort(
                                    (x, y) =>
                                        _anchorOf(x).compareTo(_anchorOf(y)),
                                  ))) ...[
                                _AttachmentCard(
                                  attachment: a,
                                  readOnly: !editing,
                                  caption: _attachmentLocation(a),
                                  onRemove: () =>
                                      setState(() => attachments.remove(a)),
                                  onTap: _openAttachment,
                                ),
                                const SizedBox(height: AppTokens.space8),
                              ],
                            ],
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

  /// Saat mengetik: lanjutkan nomor setelah Enter di baris bernomor, lalu
  /// rapikan nomor dalam satu blok saat jumlah baris berubah.
  void _onBodyChanged() {
    final previous = _lastBody;
    final current = body.text;
    _lastBody = current;
    final caret = body.selection.baseOffset;
    if (body.selection.isValid) _lastCursor = caret;
    if (previous == null) return;
    body.syncQuoteLines(previous);
    final insertedNewline =
        current.length == previous.length + 1 &&
        caret > 0 &&
        caret <= current.length &&
        current[caret - 1] == '\n' &&
        current.replaceRange(caret - 1, caret, '') == previous;
    if (insertedNewline) {
      body.continueNumberedLine();
      body.continueQuoteLine();
    }
    if ('\n'.allMatches(current).length != '\n'.allMatches(previous).length) {
      body.renumberNumberedLists();
    }
    _shiftAnchors(previous, current);
  }

  /// Posisi lampiran yang belum diatur dianggap di akhir catatan.
  int _anchorOf(AttachmentsCompanion a) =>
      a.position.value ?? (body.text.length + 1);

  /// Geser posisi lampiran mengikuti perubahan teks sebelumnya.
  void _shiftAnchors(String previous, String current) {
    if (previous == current || attachments.isEmpty) return;
    var prefix = 0;
    final limit = math.min(previous.length, current.length);
    while (prefix < limit && previous[prefix] == current[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < limit - prefix &&
        previous[previous.length - 1 - suffix] ==
            current[current.length - 1 - suffix]) {
      suffix++;
    }
    final delta = current.length - previous.length;
    final previousEnd = previous.length - suffix;
    for (var i = 0; i < attachments.length; i++) {
      final pos = attachments[i].position.value;
      if (pos == null) continue;
      final next = pos >= previousEnd
          ? pos + delta
          : pos > prefix
          ? prefix
          : pos;
      attachments[i] = attachments[i].copyWith(
        position: Value(next.clamp(0, current.length)),
      );
    }
  }

  /// Posisi sisip lampiran: akhir baris tempat kursor berada.
  int _anchorAtCursor() {
    final cursor =
        (body.selection.isValid
                ? body.selection.baseOffset
                : _lastCursor ?? body.text.length)
            .clamp(0, body.text.length);
    final newline = body.text.indexOf('\n', cursor);
    return newline == -1 ? body.text.length : newline;
  }

  Widget _referenceChip(BuildContext context) {
    return GestureDetector(
      key: const Key('note-reference'),
      onTap: editing ? _pickReference : null,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space10,
          vertical: AppTokens.space6,
        ),
        decoration: BoxDecoration(
          color: AppTokens.primarySoft,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.menu_book_outlined,
              size: 15,
              color: AppTokens.primary,
            ),
            const SizedBox(width: AppTokens.space6),
            Expanded(
              child: Text(
                _referenceLabel(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.cardRef.copyWith(
                  fontSize: AppTokens.fs12,
                  color: AppTokens.primary,
                ),
              ),
            ),
            if (editing)
              const Icon(
                Icons.edit_outlined,
                size: 15,
                color: AppTokens.primary,
              ),
          ],
        ),
      ),
    );
  }

  /// Tampilan baca: baris kutipan dirender sebagai blok bergaris tepi,
  /// sisanya sebagai teks berformat biasa. Lampiran tampil di posisinya.
  Widget _readOnlyBody(BuildContext context) {
    final text = body.text;
    final base = AppText.body14.copyWith(
      height: 1.5,
      color: AppTokens.textOf(context),
    );
    if (text.trim().isEmpty && attachments.isEmpty) {
      return Text(
        'Belum ada isi catatan.',
        style: base.copyWith(color: AppTokens.textFaint),
      );
    }
    final quoteBase = base.copyWith(
      color: AppTokens.textSoft,
      fontStyle: FontStyle.italic,
    );
    final anchored = <int, List<AttachmentsCompanion>>{};
    final trailing = <AttachmentsCompanion>[];
    for (final a in attachments) {
      final pos = a.position.value;
      if (pos == null) {
        trailing.add(a);
      } else {
        anchored.putIfAbsent(pos.clamp(0, text.length), () => []).add(a);
      }
    }
    final positions = anchored.keys.toList()..sort();
    final emitted = <int>{};
    List<Widget> cardsUpTo(int limit) {
      final out = <Widget>[];
      for (final pos in positions) {
        if (pos > limit || emitted.contains(pos)) continue;
        emitted.add(pos);
        for (final a in anchored[pos]!) {
          out.add(_attachmentTile(a));
        }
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
    for (final a in trailing) {
      blocks.add(_attachmentTile(a));
    }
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

  /// Keterangan lokasi lampiran relatif terhadap baris catatan.
  String _attachmentLocation(AttachmentsCompanion a) {
    final pos = a.position.value;
    if (pos == null) return 'Di akhir catatan';
    final before = body.text.substring(0, pos.clamp(0, body.text.length));
    return 'Setelah baris ${'\n'.allMatches(before).length + 1}';
  }

  /// Panel format teks: pratinjau langsung, jenis huruf, ukuran, perataan,
  /// dan palet warna. Pilihan aktif ditandai agar terasa responsif.
  Future<void> _openTypography() async {
    final initial = body.formatAtSelection();
    var family = initial?.fontFamily;
    var size = initial?.fontSize ?? 14.0;
    var color = initial?.color;
    var align = initial?.textAlign;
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
                          body.setFontFamily(null);
                        },
                      ),
                      _SegmentedOption(
                        key: const Key('note-family-serif'),
                        label: 'Serif',
                        fontFamily: 'serif',
                        selected: family == 'serif',
                        onTap: () {
                          setSheetState(() => family = 'serif');
                          body.setFontFamily('serif');
                        },
                      ),
                      _SegmentedOption(
                        key: const Key('note-family-mono'),
                        label: 'Mono',
                        fontFamily: 'monospace',
                        selected: family == 'mono',
                        onTap: () {
                          setSheetState(() => family = 'mono');
                          body.setFontFamily('mono');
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
                        body.setFontSize(next);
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
                            body.setTextAlign('left');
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
                            body.setTextAlign('center');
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
                            body.setTextAlign('right');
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
                            body.setTextAlign('justify');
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
                          body.setColor(null);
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
                            body.setColor(c.color);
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

  Future<void> _pickAttachment() async {
    // Kunci posisi sebelum sheet dibuka; fokus kolom isian bisa berubah.
    final anchor = _anchorAtCursor();
    final kind = await showAttachmentKind(context);
    if (kind == null || !mounted) return;
    final a = await showAttachmentSheet(context, kind);
    if (a != null && mounted) {
      setState(() => attachments.add(a.copyWith(position: Value(anchor))));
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
          mime: key.endsWith('.mp4') ? 'video/mp4' : 'video/webm',
        );
      case 'voice':
        final voiceMime = key.endsWith('.mp4')
            ? 'audio/mp4'
            : key.endsWith('.ogg')
            ? 'audio/ogg'
            : 'audio/webm';
        await scope.audio.playKey(key, mime: voiceMime);
        if (scope.audio.error != null) {
          messenger.showSnackBar(SnackBar(content: Text(scope.audio.error!)));
        } else {
          messenger.showSnackBar(
            const SnackBar(content: Text('Memutar rekaman…')),
          );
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
  });

  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onUnderline;
  final VoidCallback onBullets;
  final VoidCallback onNumbers;
  final VoidCallback onQuote;
  final VoidCallback onTypography;
  final VoidCallback onAttach;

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
          const Spacer(),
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
  const _ReferenceSheet({required this.startVerseId, this.endVerseId});

  final int startVerseId;
  final int? endVerseId;

  @override
  State<_ReferenceSheet> createState() => _ReferenceSheetState();
}

class _ReferenceSheetState extends State<_ReferenceSheet> {
  late int bookId = widget.startVerseId ~/ 1000000;
  late int chapter = (widget.startVerseId % 1000000) ~/ 1000;
  late int start = widget.startVerseId % 1000;
  late int end = widget.endVerseId != null
      ? widget.endVerseId! % 1000
      : widget.startVerseId % 1000;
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
    required this.controller,
    required this.onChanged,
    required this.style,
    required this.hintStyle,
  });

  final NoteTextController controller;
  final ValueChanged<String> onChanged;
  final TextStyle style;
  final TextStyle hintStyle;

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
                  key: const Key('note-body'),
                  controller: controller,
                  minLines: 6,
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
                    hintText: 'Tulis renungan…',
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
    this.caption,
  });

  final AttachmentsCompanion attachment;
  final VoidCallback onRemove;
  final ValueChanged<AttachmentsCompanion> onTap;
  final bool readOnly;

  /// Keterangan posisi lampiran di dalam catatan (saat mengedit).
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final kind = attachment.kind.value;
    final children = switch (kind) {
      'voice' => [
        _playCircle(40, 9),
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
              Text(_clock(attachment.durationMs.value), style: AppText.meta11),
            ],
          ),
        ),
        const SizedBox(width: AppTokens.space8),
        SizedBox(
          width: 120,
          child: Stack(
            children: [
              Container(height: 4, color: AppTokens.border),
              Container(
                height: 4,
                width: 54,
                decoration: BoxDecoration(
                  color: AppTokens.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ],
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
          Container(
            height: kind == 'voice' ? 62 : 120,
            padding: kind == 'voice'
                ? const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                    vertical: AppTokens.space10,
                  )
                : EdgeInsets.zero,
            decoration: kind == 'voice'
                ? BoxDecoration(
                    color: AppTokens.surfaceOf(context),
                    borderRadius: BorderRadius.circular(AppTokens.radius10),
                    border: Border.all(color: AppTokens.borderOf(context)),
                  )
                : null,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: children,
            ),
          ),
          const SizedBox(height: AppTokens.space6),
          Row(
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
                    if (caption != null)
                      Text(
                        caption!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.meta10.copyWith(
                          fontSize: AppTokens.fs10,
                          color: AppTokens.textFaint,
                        ),
                      ),
                  ],
                ),
              ),
              if (!readOnly)
                GestureDetector(
                  onTap: onRemove,
                  child: const Icon(
                    Icons.close,
                    size: 14,
                    color: AppTokens.textFaint,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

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

  static String _clock(int? ms) {
    final d = Duration(milliseconds: ms ?? 0);
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return ms == null ? '—' : '$m:$s';
  }
}
