import 'dart:async';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../core/db/user_db.dart';
import '../../shared/note_markup.dart';
import '../../shared/widgets/app_top_bar.dart';
import '../video_player/video_sheet.dart';
import 'attachment_sheet.dart';
import 'tag_sheet.dart';

/// Editor catatan (mockup 9): bar + toolbar + baris tag + kartu isi.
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
  final body = NoteTextController();
  final tags = <TagRow>[];
  final attachments = <AttachmentsCompanion>[];
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final store = AppScope.of(context).highlights;
    if (widget.noteId != null) {
      final note = await store.db.note(widget.noteId!);
      if (note != null) {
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

  Future<void> _save() async {
    final store = AppScope.of(context).highlights;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => saving = true);
    final id =
        widget.noteId ??
        await store.db.saveNote(
          verseId: widget.verseId,
          body: body.serialize(),
          tagIds: [for (final t in tags) t.id],
        );
    if (widget.noteId != null) {
      await store.db.saveNote(
        id: widget.noteId,
        verseId: widget.verseId,
        body: body.serialize(),
        tagIds: [for (final t in tags) t.id],
      );
    }
    await store.db.saveAttachments(id, [
      for (final a in attachments) a.copyWith(noteId: Value(id)),
    ]);
    await store.load();
    if (!mounted) return;
    context.pop();
    messenger.showSnackBar(const SnackBar(content: Text('Catatan disimpan')));
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).highlights;
    final reference =
        widget.reference ??
        store.verseLabels[widget.verseId] ??
        'Ayat ${widget.verseId}';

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
            onTap: loading || saving ? null : _save,
            behavior: HitTestBehavior.opaque,
            child: Text(
              saving ? 'Menyimpan…' : 'Simpan',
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
                _Toolbar(
                  onBold: body.toggleBold,
                  onItalic: body.toggleItalic,
                  onUnderline: body.toggleUnderline,
                  onList: () => body.insertText('• ', atLineStart: true),
                  onQuote: () => body.insertText('"'),
                  onAttach: _pickAttachment,
                ),
                _TagRow(
                  tags: tags,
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
                            TextField(
                              controller: body,
                              minLines: 6,
                              maxLines: null,
                              keyboardType: TextInputType.multiline,
                              cursorColor: AppTokens.primary,
                              style: AppText.body14.copyWith(
                                height: 1.5,
                                color: AppTokens.textOf(context),
                              ),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: 'Tulis renungan…',
                                hintStyle: AppText.body14.copyWith(
                                  color: AppTokens.textFaint,
                                ),
                              ),
                            ),
                            if (attachments.isNotEmpty) ...[
                              const SizedBox(height: AppTokens.space12),
                              for (final a in attachments) ...[
                                _AttachmentCard(
                                  attachment: a,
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

  Future<void> _pickAttachment() async {
    final kind = await showAttachmentKind(context);
    if (kind == null || !mounted) return;
    final a = await showAttachmentSheet(context, kind);
    if (a != null && mounted) setState(() => attachments.add(a));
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

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.onBold,
    required this.onItalic,
    required this.onUnderline,
    required this.onList,
    required this.onQuote,
    required this.onAttach,
  });

  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onUnderline;
  final VoidCallback onList;
  final VoidCallback onQuote;
  final VoidCallback onAttach;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppTokens.toolbarHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        border: Border(
          top: BorderSide(color: AppTokens.borderOf(context)),
          bottom: BorderSide(color: AppTokens.borderOf(context)),
        ),
      ),
      child: Row(
        children: [
          _tool('B', FontWeight.bold, onBold),
          const SizedBox(width: AppTokens.space10),
          _tool('I', FontWeight.normal, onItalic, italic: true),
          const SizedBox(width: AppTokens.space10),
          _tool('U', FontWeight.normal, onUnderline, underline: true),
          const SizedBox(width: AppTokens.space10),
          Container(width: 1, height: 20, color: AppTokens.borderOf(context)),
          const SizedBox(width: AppTokens.space10),
          _tool('• Daftar', FontWeight.normal, onList, size: AppTokens.fs11),
          const SizedBox(width: AppTokens.space10),
          _tool('❝', FontWeight.normal, onQuote, color: AppTokens.primary),
          const Spacer(),
          GestureDetector(
            onTap: onAttach,
            child: Container(
              height: 25,
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space10,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              ),
              child: Text(
                '+ Lampiran',
                style: AppText.buttonSm.copyWith(color: AppTokens.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tool(
    String label,
    FontWeight weight,
    VoidCallback onTap, {
    bool italic = false,
    bool underline = false,
    double size = AppTokens.fs13,
    Color? color,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Text(
        label,
        style: TextStyle(
          fontFamily: AppTokens.fontFamily,
          fontSize: size,
          fontWeight: weight,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          decoration: underline ? TextDecoration.underline : null,
          color: color ?? AppTokens.text,
        ),
      ),
    );
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({
    required this.tags,
    required this.onAdd,
    required this.onRemove,
  });

  final List<TagRow> tags;
  final VoidCallback onAdd;
  final ValueChanged<TagRow> onRemove;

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
              child: GestureDetector(
                onTap: () => onRemove(t),
                child: Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space10,
                  ),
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
                ),
              ),
            ),
            const SizedBox(width: AppTokens.space6),
          ],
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
}

class _AttachmentCard extends StatelessWidget {
  const _AttachmentCard({
    required this.attachment,
    required this.onRemove,
    required this.onTap,
  });

  final AttachmentsCompanion attachment;
  final VoidCallback onRemove;
  final ValueChanged<AttachmentsCompanion> onTap;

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
                child: Text(
                  attachment.storageKey.value.split('/').last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta11,
                ),
              ),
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
