import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;

import '../db/user_db.dart';
import 'storage_factory.dart';

/// Paket ekspor: `catatan.json` + `media/…` di dalam satu ZIP.
class PackageService {
  PackageService(this.db, {this.storage});

  final UserDb db;

  /// Tanpa storage, ekspor hanya berisi metadata lampiran (tanpa file).
  final StorageService? storage;

  Future<Uint8List> buildPackageBytes(List<int> noteIds) async {
    final archive = Archive();
    final notes = <Map<String, dynamic>>[];
    for (final id in noteIds) {
      final note = await db.note(id);
      if (note == null) continue;
      final tags = await db.tagsOf(id);
      final attachments = await db.attachmentsOf(id);
      final references = await db.referencesOf(id);
      final attachmentJson = <Map<String, dynamic>>[];
      for (final a in attachments) {
        final entry = <String, dynamic>{
          'kind': a.kind,
          'storage_key': a.storageKey,
          'bytes_size': a.bytesSize,
          'duration_ms': a.durationMs,
          'position': a.position,
        };
        final bytes = await storage?.readFile(a.storageKey);
        if (bytes != null && bytes.isNotEmpty) {
          final path = 'media/$id/${_baseName(a.storageKey)}';
          archive.addFile(ArchiveFile(path, bytes.length, bytes));
          entry['file'] = path;
        }
        attachmentJson.add(entry);
      }
      notes.add({
        'id': note.id,
        'verse_id': note.verseId,
        'title': note.title,
        'ref_end_verse_id': note.refEndVerseId,
        'body': note.body,
        'created_at': note.createdAt.toIso8601String(),
        'updated_at': note.updatedAt.toIso8601String(),
        'tags': [for (final t in tags) t.name],
        'attachments': attachmentJson,
        'references': [
          for (final r in references)
            {
              'start_verse_id': r.startVerseId,
              'end_verse_id': r.endVerseId,
              'position': r.position,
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

  /// Catatan yang sudah ada dilewati; tag dan media dipulihkan ke id/key lokal.
  Future<int> importPackageBytes(Uint8List zipBytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } on ArchiveException {
      throw const FormatException('File ZIP tidak valid.');
    }
    final files = {
      for (final f in archive.files)
        if (f.isFile) _normalize(f.name): f,
    };

    // Nama file JSON bisa berubah bila ZIP diekstrak ulang oleh OS; pilih
    // JSON pertama yang berisi daftar `notes`.
    Map<String, dynamic>? data;
    for (final entry in files.entries) {
      if (!entry.key.toLowerCase().endsWith('.json')) continue;
      if (entry.key.startsWith('__MACOSX/')) continue;
      try {
        final decoded = jsonDecode(
          utf8.decode(entry.value.content as List<int>, allowMalformed: true),
        );
        if (decoded is Map && decoded['notes'] is List) {
          data = decoded.cast<String, dynamic>();
          break;
        }
      } catch (_) {}
    }
    if (data == null) {
      throw const FormatException(
        'ZIP tidak berisi catatan.json. Ekspor ulang dari menu Ekspor catatan.',
      );
    }

    final notes = (data['notes'] as List?) ?? const [];
    final exportTag = '${data['exported_at'] ?? ''}';
    var imported = 0;

    // Ambil sekali di awal (bukan di dalam loop) agar impor tidak O(n²).
    // Set sumber/id dipakai untuk cek duplikat tanpa scan ulang seluruh DB.
    final existing = await db.allNotes();
    final existingSourceIds = <String>{
      for (final n in existing)
        if (n.importedFrom != null) n.importedFrom!,
    };
    final existingKeys = <(int, String, String?)>{
      for (final n in existing)
        n.body.isNotEmpty
            ? (n.verseId, n.body, null)
            : (n.verseId, '', n.title),
    };

    for (final raw in notes) {
      final note = raw as Map;
      final body = '${note['body'] ?? ''}';
      final title = '${note['title'] ?? ''}';
      final verseId = (note['verse_id'] as num?)?.toInt() ?? 0;
      final refEndVerseId = (note['ref_end_verse_id'] as num?)?.toInt();
      final rawAttachments = (note['attachments'] as List?) ?? const [];
      final rawReferences = (note['references'] as List?) ?? const [];
      // Catatan tanpa teks tetap diimpor bila punya lampiran/referensi.
      if (body.isEmpty &&
          title.isEmpty &&
          rawAttachments.isEmpty &&
          rawReferences.isEmpty) {
        continue;
      }

      final sourceId = exportTag.isEmpty || note['id'] == null
          ? null
          : 'package:$exportTag:${note['id']}';
      if (sourceId != null) {
        if (existingSourceIds.contains(sourceId)) continue;
      } else {
        final key = body.isNotEmpty
            ? (verseId, body, null)
            : (verseId, '', title);
        if (existingKeys.contains(key)) continue;
      }

      final tagIds = <int>[];
      for (final name in (note['tags'] as List?) ?? const []) {
        tagIds.add(await db.createTag('$name'));
      }
      final noteId = await db.saveNote(
        verseId: verseId,
        body: body,
        title: title,
        refEndVerseId: refEndVerseId,
        tagIds: tagIds,
        importedFrom: sourceId,
      );

      final attachments = <AttachmentsCompanion>[];
      for (final rawAttachment in rawAttachments) {
        final attachment = rawAttachment as Map;
        final kind = '${attachment['kind'] ?? ''}';
        var storageKey = '${attachment['storage_key'] ?? ''}';
        var bytesSize = (attachment['bytes_size'] as num?)?.toInt() ?? 0;
        final path = attachment['file'] as String?;
        if (storage != null && path != null) {
          final entry = files[_normalize(path)];
          if (entry != null) {
            final bytes = Uint8List.fromList(entry.content as List<int>);
            storageKey =
                'attach_${DateTime.now().microsecondsSinceEpoch}_'
                '${_baseName(storageKey)}';
            await storage!.saveFile(storageKey, bytes);
            bytesSize = bytes.length;
          }
        }
        if (kind.isEmpty || storageKey.isEmpty) continue;
        attachments.add(
          AttachmentsCompanion.insert(
            noteId: noteId,
            kind: kind,
            storageKey: storageKey,
            bytesSize: Value(bytesSize),
            durationMs: Value(
              (attachment['duration_ms'] as num?)?.toInt() ?? 0,
            ),
            position: Value((attachment['position'] as num?)?.toInt()),
          ),
        );
      }
      if (attachments.isNotEmpty) {
        await db.saveAttachments(noteId, attachments);
      }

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
      // ZIP lama tanpa `references`: pakai ayat utama sebagai referensi.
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
      if (refs.isNotEmpty) await db.saveReferences(noteId, refs);
      if (sourceId != null) {
        existingSourceIds.add(sourceId);
      } else {
        existingKeys.add(
          body.isNotEmpty ? (verseId, body, null) : (verseId, '', title),
        );
      }
      imported++;
    }
    return imported;
  }
}

/// Samakan pemisah path ZIP lintas OS (`\` dari Windows, `./` dari ekstrak).
String _normalize(String path) =>
    path.replaceAll('\\', '/').replaceFirst(RegExp(r'^\./'), '');

String _baseName(String key) {
  final parts = key.split('/');
  final last = parts.isEmpty ? key : parts.last;
  return last.isEmpty ? 'media' : last.replaceAll(RegExp(r'[^\w.\-]'), '_');
}
