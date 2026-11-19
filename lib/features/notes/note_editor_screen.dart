import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../../shared/widgets/tag_chip.dart';
import 'attachment_sheet.dart';
import 'tag_sheet.dart';
import '../video_player/video_sheet.dart';

/// Editor catatan: teks bebas + toolbar + tag + media.
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({
    required this.noteId,
    required this.verseId,
    this.reference,
    super.key,
  });

  final int? noteId;
  final int verseId;
  final String? reference;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final body = TextEditingController();
  final tags = <TagRow>[];
  final attachments = <AttachmentsCompanion>[];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = AppScope.of(context).highlights;
    if (widget.noteId != null) {
      final note = await store.db.note(widget.noteId!);
      if (note != null) {
        body.text = note.body;
        tags.addAll(await store.db.tagsOf(note.id));
        attachments.addAll(
          (await store.db.attachmentsOf(note.id)).map(
            (a) => AttachmentsCompanion.insert(
              noteId: note.id,
              kind: a.kind,
              storageKey: a.storageKey,
              bytesSize: Value(a.bytesSize),
              durationMs: Value(a.durationMs),
            ),
          ),
        );
      }
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    body.dispose();
    super.dispose();
  }

  void _wrap(String before, String after) {
    final selection = body.selection;
    final text = body.text;
    if (!selection.isValid) {
      body.text = '$text$before$after';
      return;
    }
    final selected = text.substring(selection.start, selection.end);
    body.value = TextEditingValue(
      text: text.replaceRange(selection.start, selection.end,
          '$before$selected$after'),
      selection: TextSelection.collapsed(
        offset: selection.end + before.length + after.length,
      ),
    );
  }

  Future<void> _save() async {
    final store = AppScope.of(context).highlights;
    final id = widget.noteId ??
        await store.db.saveNote(
          verseId: widget.verseId,
          body: body.text,
          tagIds: [for (final t in tags) t.id],
        );
    if (widget.noteId != null) {
      await store.db.saveNote(
        id: widget.noteId,
        verseId: widget.verseId,
        body: body.text,
        tagIds: [for (final t in tags) t.id],
      );
    }
    await store.db.saveAttachments(
      id,
      [
        for (final a in attachments) a.copyWith(noteId: Value(id)),
      ],
    );
    await store.load();
    if (mounted) {
      context.pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan disimpan')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).highlights;
    final reference = widget.reference ??
        store.verseLabels[widget.verseId] ??
        'Ayat ${widget.verseId}';

    return Scaffold(
      appBar: AppTopBar(
        title: widget.noteId == null ? 'Catatan Baru' : 'Edit Catatan',
        showBack: true,
        actions: [
          TextButton(
            onPressed: loading ? null : _save,
            child: const Text(
              'Simpan',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                Text(
                  reference,
                  style: AppText.meta.copyWith(
                    color: AppTokens.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                TextField(
                  controller: body,
                  maxLines: 8,
                  minLines: 5,
                  style: AppText.verse.copyWith(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Tulis renungan…',
                    filled: true,
                    fillColor: AppTokens.primarySoft,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                Row(
                  children: [
                    _tool(Icons.format_bold, () => _wrap('**', '**')),
                    _tool(Icons.format_italic, () => _wrap('_', '_')),
                    _tool(Icons.format_underline, () => _wrap('<u>', '</u>')),
                    _tool(Icons.format_list_bulleted, () => _wrap('• ', '')),
                    _tool(Icons.format_quote, () => _wrap('"', '"')),
                  ],
                ),
                const SizedBox(height: AppTokens.space12),
                Wrap(
                  spacing: AppTokens.space6,
                  runSpacing: AppTokens.space6,
                  children: [
                    for (final t in tags)
                      TagChip(
                        label: t.name,
                        selected: true,
                        onRemove: () => setState(() => tags.remove(t)),
                      ),
                    TagChip(
                      label: '+ Tag',
                      onTap: () async {
                        final picked = await showTagSheet(context);
                        if (picked != null && mounted) {
                          setState(() => tags.add(picked));
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space16),
                if (attachments.isNotEmpty) ...[
                  Text('Lampiran', style: AppText.pericope.copyWith(fontSize: 14)),
                  const SizedBox(height: AppTokens.space8),
                  for (final a in attachments)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        switch (a.kind.value) {
                          'voice' => Icons.mic_none,
                          'video' => Icons.videocam_outlined,
                          _ => Icons.image_outlined,
                        },
                        color: AppTokens.primary,
                      ),
                      title: Text(
                        switch (a.kind.value) {
                          'voice' => 'Rekaman suara',
                          'video' => 'Video',
                          _ => 'Foto',
                        },
                        style: AppText.body,
                      ),
                      subtitle: Text(
                        a.storageKey.value,
                        style: AppText.meta.copyWith(fontSize: 10),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => attachments.remove(a)),
                      ),
                      onTap: a.kind.value == 'video'
                          ? () => showVideoSheet(
                                context,
                                storageKey: a.storageKey.value,
                              )
                          : a.kind.value == 'voice'
                              ? null
                              : null,
                    ),
                ],
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final a = await showAttachmentSheet(context, 'voice');
                        if (a != null && mounted) {
                          setState(() => attachments.add(a));
                        }
                      },
                      icon: const Icon(Icons.mic_none, size: 18),
                      label: const Text('Suara'),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final a = await showAttachmentSheet(context, 'photo');
                        if (a != null && mounted) {
                          setState(() => attachments.add(a));
                        }
                      },
                      icon: const Icon(Icons.image_outlined, size: 18),
                      label: const Text('Foto'),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final a = await showAttachmentSheet(context, 'video');
                        if (a != null && mounted) {
                          setState(() => attachments.add(a));
                        }
                      },
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: const Text('Video'),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _tool(IconData icon, VoidCallback onTap) => IconButton(
        icon: Icon(icon, size: 20),
        onPressed: onTap,
        color: AppTokens.text,
      );
}
