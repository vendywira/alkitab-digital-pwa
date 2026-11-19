import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../db/user_db.dart';

/// Paket ekspor: `catatan.json` + `media/…` di dalam satu ZIP.
class PackageService {
  PackageService(this.db);

  final UserDb db;

  Future<Uint8List> buildPackageBytes(List<int> noteIds) async {
    final archive = Archive();
    final notes = <Map<String, dynamic>>[];
    for (final id in noteIds) {
      final note = await db.note(id);
      if (note == null) continue;
      final tags = await db.tagsOf(id);
      final attachments = await db.attachmentsOf(id);
      notes.add({
        'id': note.id,
        'verse_id': note.verseId,
        'body': note.body,
        'created_at': note.createdAt.toIso8601String(),
        'updated_at': note.updatedAt.toIso8601String(),
        'tags': [for (final t in tags) t.name],
        'attachments': [
          for (final a in attachments)
            {
              'kind': a.kind,
              'storage_key': a.storageKey,
              'bytes_size': a.bytesSize,
              'duration_ms': a.durationMs,
            },
        ],
      });
    }
    final json = const JsonEncoder.withIndent('  ').convert({
      'format': 'alkitab.notes',
      'version': 1,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'notes': notes,
    });
    final bytes = utf8.encode(json);
    archive.addFile(ArchiveFile('catatan.json', bytes.length, bytes));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  /// Catatan yang sudah ada dilewati; tag dipetakan ulang ke id lokal.
  Future<int> importPackageBytes(Uint8List zipBytes) async {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final file = archive.files
        .where((f) => f.isFile && f.name.endsWith('catatan.json'))
        .firstOrNull;
    if (file == null) return 0;

    final data = jsonDecode(utf8.decode(file.content as List<int>)) as Map;
    final notes = (data['notes'] as List?) ?? const [];
    var imported = 0;

    for (final raw in notes) {
      final note = raw as Map;
      final body = '${note['body'] ?? ''}';
      final verseId = (note['verse_id'] as num?)?.toInt() ?? 0;
      if (body.isEmpty) continue;

      final existing = await db.allNotes();
      if (existing.any((n) => n.verseId == verseId && n.body == body)) continue;

      final tagIds = <int>[];
      for (final name in (note['tags'] as List?) ?? const []) {
        tagIds.add(await db.createTag('$name'));
      }
      await db.saveNote(
        verseId: verseId,
        body: body,
        tagIds: tagIds,
      );
      imported++;
    }
    return imported;
  }
}
