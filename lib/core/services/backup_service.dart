import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/user_db.dart';

/// Batas skema cadangan; naikkan kalau format JSON berubah.
const int backupFormatVersion = 1;
const String backupFormatName = 'alkitab-backup';

/// Cadangkan data tulisan pengguna: catatan, sorotan, bookmark, tag, dan
/// referensi di dalam catatan.
///
/// Lampiran (rekaman/foto) TIDAK ikut: isinya blob besar di storage perangkat.
/// ponytail: tambahkan `attachments` + media base64 kalau backup lampiran
/// mulai dibutuhkan; ukurannya bisa puluhan MB per rekaman.
class BackupService {
  BackupService(this.db);

  final UserDb db;

  Future<String> exportJson() async {
    final payload = <String, Object?>{
      'format': backupFormatName,
      'version': backupFormatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'highlights': [
        for (final h in await db.select(db.highlights).get())
          {
            'verseId': h.verseId,
            'refEndVerseId': h.refEndVerseId,
            'color': h.color,
            'updatedAt': h.updatedAt.toIso8601String(),
          },
      ],
      'notes': [
        for (final n in await db.select(db.notes).get())
          {
            'id': n.id,
            'verseId': n.verseId,
            'title': n.title,
            'body': n.body,
            'refEndVerseId': n.refEndVerseId,
            'createdAt': n.createdAt.toIso8601String(),
            'updatedAt': n.updatedAt.toIso8601String(),
            'importedFrom': n.importedFrom,
          },
      ],
      'bookmarks': [
        for (final b in await db.select(db.bookmarks).get())
          {
            'verseId': b.verseId,
            'refEndVerseId': b.refEndVerseId,
            'createdAt': b.createdAt.toIso8601String(),
          },
      ],
      'tags': [
        for (final t in await db.select(db.tags).get())
          {'id': t.id, 'name': t.name},
      ],
      'noteTags': [
        for (final l in await db.select(db.noteTags).get())
          {'noteId': l.noteId, 'tagId': l.tagId},
      ],
      'verseTags': [
        for (final l in await db.select(db.verseTags).get())
          {'verseId': l.verseId, 'tagId': l.tagId},
      ],
      'noteReferences': [
        for (final r in await db.select(db.noteReferences).get())
          {
            'id': r.id,
            'noteId': r.noteId,
            'startVerseId': r.startVerseId,
            'endVerseId': r.endVerseId,
            'position': r.position,
          },
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Gabungkan cadangan ke DB yang ada. Baris dengan ID sama ditimpa; tag
  /// dicocokkan lewat nama supaya tidak melanggar UNIQUE(name).
  Future<Map<String, int>> importJson(String source) async {
    final map = jsonDecode(source);
    if (map is! Map || map['format'] != backupFormatName) {
      throw const FormatException('Bukan berkas cadangan Alkitab.');
    }
    final version = _int(map['version']) ?? 0;
    if (version > backupFormatVersion) {
      throw const FormatException('Cadangan dari versi aplikasi lebih baru.');
    }

    final counts = <String, int>{};
    await db.transaction(() async {
      final notes = _list(map['notes']);
      for (final n in notes) {
        await db.into(db.notes).insertOnConflictUpdate(
          NotesCompanion(
            id: Value(_int(n['id'])!),
            verseId: Value(_int(n['verseId'])!),
            title: Value(_string(n['title'])),
            body: Value(_string(n['body'])),
            refEndVerseId: Value(_int(n['refEndVerseId'])),
            createdAt: Value(_date(n['createdAt'])),
            updatedAt: Value(_date(n['updatedAt'])),
            importedFrom: Value(_nullableString(n['importedFrom'])),
          ),
        );
      }
      counts['notes'] = notes.length;

      final highlights = _list(map['highlights']);
      for (final h in highlights) {
        await db.into(db.highlights).insertOnConflictUpdate(
          HighlightsCompanion(
            verseId: Value(_int(h['verseId'])!),
            refEndVerseId: Value(_int(h['refEndVerseId'])),
            color: Value(_string(h['color'])),
            updatedAt: Value(_date(h['updatedAt'])),
          ),
        );
      }
      counts['highlights'] = highlights.length;

      final bookmarks = _list(map['bookmarks']);
      for (final b in bookmarks) {
        await db.into(db.bookmarks).insertOnConflictUpdate(
          BookmarksCompanion(
            verseId: Value(_int(b['verseId'])!),
            refEndVerseId: Value(_int(b['refEndVerseId'])),
            createdAt: Value(_date(b['createdAt'])),
          ),
        );
      }
      counts['bookmarks'] = bookmarks.length;

      final references = _list(map['noteReferences']);
      for (final r in references) {
        await db.into(db.noteReferences).insertOnConflictUpdate(
          NoteReferencesCompanion(
            id: Value(_int(r['id'])!),
            noteId: Value(_int(r['noteId'])!),
            startVerseId: Value(_int(r['startVerseId'])!),
            endVerseId: Value(_int(r['endVerseId'])),
            position: Value(_int(r['position'])),
          ),
        );
      }
      counts['references'] = references.length;

      // Tag: cocokkan nama dulu, baru ID. Peta ID lama -> ID baru dipakai
      // tautan di bawah supaya cadangan dari perangkat lain tetap konsisten.
      final tagIds = <int, int>{};
      final existing = {
        for (final t in await db.select(db.tags).get()) t.name: t.id,
      };
      var tags = 0;
      for (final t in _list(map['tags'])) {
        final oldId = _int(t['id'])!;
        final name = _string(t['name']);
        var id = existing[name];
        if (id == null) {
          try {
            await db
                .into(db.tags)
                .insert(TagsCompanion(id: Value(oldId), name: Value(name)));
            id = oldId;
          } catch (_) {
            // ID lama sudah dipakai tag lain: biarkan autoincrement.
            await db
                .into(db.tags)
                .insert(TagsCompanion(name: Value(name)));
            id = (await (db.select(
              db.tags,
            )..where((t) => t.name.equals(name))).getSingle()).id;
          }
          existing[name] = id;
        }
        tagIds[oldId] = id;
        tags++;
      }
      counts['tags'] = tags;

      var links = 0;
      for (final l in _list(map['noteTags'])) {
        final tagId = tagIds[_int(l['tagId'])];
        if (tagId == null) continue;
        await db.into(db.noteTags).insert(
          NoteTagsCompanion(
            noteId: Value(_int(l['noteId'])!),
            tagId: Value(tagId),
          ),
          mode: InsertMode.insertOrIgnore,
        );
        links++;
      }
      for (final l in _list(map['verseTags'])) {
        final tagId = tagIds[_int(l['tagId'])];
        if (tagId == null) continue;
        await db.into(db.verseTags).insert(
          VerseTagsCompanion(
            verseId: Value(_int(l['verseId'])!),
            tagId: Value(tagId),
          ),
          mode: InsertMode.insertOrIgnore,
        );
        links++;
      }
      counts['links'] = links;
    });
    return counts;
  }
}

List<Map<String, Object?>> _list(Object? value) => [
  for (final item in (value as List? ?? const []))
    if (item is Map) item.cast<String, Object?>(),
];

int? _int(Object? value) => switch (value) {
  final num n => n.toInt(),
  final String s => int.tryParse(s),
  _ => null,
};

String _string(Object? value) => value is String ? value : '';

String? _nullableString(Object? value) => value is String ? value : null;

DateTime _date(Object? value) =>
    value is String ? DateTime.tryParse(value) ?? DateTime.now() : DateTime.now();
