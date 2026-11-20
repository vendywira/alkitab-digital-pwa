import 'dart:typed_data';

import 'package:alkitab_pwa/app/scope.dart';
import 'package:alkitab_pwa/app/theme/tokens.dart';
import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/services/package_service.dart';
import 'package:alkitab_pwa/features/notes/export_sheet.dart';
import 'package:alkitab_pwa/features/notes/import_sheet.dart';
import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  testWidgets('koleksi: pilih, hapus, urungkan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan Saya'), findsOneWidget);
    expect(h.deps.highlights.notes.length, 4);
    expect(find.text('Tekan lama kartu untuk memilih'), findsOneWidget);

    final firstCard = find.textContaining('Terang pertama adalah');
    await tester.longPress(firstCard);
    await tester.pumpAndSettle();

    expect(find.text('1 dipilih'), findsOneWidget);

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('1 catatan dihapus'), findsOneWidget);
    expect(h.deps.highlights.notes.length, 3);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.notes.length, 4);
  });

  test('buildPackageBytes menghasilkan ZIP berisi catatan.json', () async {
    final h = await makeHarness();
    addTearDown(h.close);

    final ids = h.deps.highlights.notes.take(2).map((n) => n.id).toList();
    final package = PackageService(h.user);
    final bytes = await package.buildPackageBytes(ids);
    final archive = ZipDecoder().decodeBytes(bytes);

    expect(archive.files.any((f) => f.name == 'catatan.json'), isTrue);
    expect(bytes.length, greaterThan(10));
  });

  testWidgets('sheet ekspor mengirim ZIP catatan terpilih', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    final noteId = h.deps.highlights.notes.first.id;
    Uint8List? saved;
    String? savedName;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppScope(
          bible: h.deps.bible,
          highlights: h.deps.highlights,
          settings: h.deps.settings,
          downloads: h.deps.downloads,
          sync: h.deps.sync,
          audio: h.deps.audio,
          video: h.deps.video,
          storage: h.deps.storage,
          audioService: h.deps.audioService,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showExportSheet(
                  context,
                  [noteId],
                  saveFile: (name, bytes, {mime = ''}) async {
                    savedName = name;
                    saved = bytes;
                  },
                  // Berbagi tidak tersedia: harus jatuh ke simpan/unduh.
                  shareFile: (name, bytes, {mime = '', text}) async => false,
                ),
                child: const Text('buka ekspor'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka ekspor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bagikan ZIP'));
    await tester.pumpAndSettle();

    expect(savedName, 'alkitab-catatan.zip');
    final archive = ZipDecoder().decodeBytes(saved!);
    expect(archive.files.any((f) => f.name == 'catatan.json'), isTrue);
    expect(find.textContaining('diunduh'), findsOneWidget);
  });

  testWidgets('sheet ekspor bisa membagikan ZIP lewat share sheet', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
    final noteId = h.deps.highlights.notes.first.id;
    Uint8List? sharedBytes;
    String? sharedName;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppScope(
          bible: h.deps.bible,
          highlights: h.deps.highlights,
          settings: h.deps.settings,
          downloads: h.deps.downloads,
          sync: h.deps.sync,
          audio: h.deps.audio,
          video: h.deps.video,
          storage: h.deps.storage,
          audioService: h.deps.audioService,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showExportSheet(
                  context,
                  [noteId],
                  saveFile: (name, bytes, {mime = ''}) async {},
                  shareFile: (name, bytes, {mime = '', text}) async {
                    sharedName = name;
                    sharedBytes = bytes;
                    return true;
                  },
                ),
                child: const Text('buka ekspor'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka ekspor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bagikan ZIP'));
    await tester.pumpAndSettle();

    expect(sharedName, 'alkitab-catatan.zip');
    expect(ZipDecoder().decodeBytes(sharedBytes!).files, isNotEmpty);
    expect(find.textContaining('siap dibagikan'), findsOneWidget);
  });

  testWidgets('sheet impor menambahkan catatan dari ZIP', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    final id = await h.user.saveNote(
      verseId: 1001001,
      body: 'Catatan impor uji',
    );
    final bytes = await PackageService(h.user).buildPackageBytes([id]);
    await h.user.deleteNotes([id]);
    await h.deps.highlights.load();
    final before = h.deps.highlights.notes.length;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppScope(
          bible: h.deps.bible,
          highlights: h.deps.highlights,
          settings: h.deps.settings,
          downloads: h.deps.downloads,
          sync: h.deps.sync,
          audio: h.deps.audio,
          video: h.deps.video,
          storage: h.deps.storage,
          audioService: h.deps.audioService,
          child: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showImportSheet(
                  context,
                  pickFile: ({String accept = '.zip'}) async => bytes,
                ),
                child: const Text('buka impor'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('buka impor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih file ZIP'));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.notes.length, before + 1);
    expect(find.text('1 catatan diimpor'), findsOneWidget);
  });

  test('ZIP ekspor menyertakan media dan impor memulihkannya', () async {
    final h = await makeHarness();
    addTearDown(h.close);

    final id = await h.user.saveNote(
      verseId: 1001001,
      body: 'Catatan dengan media',
    );
    final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
    await h.deps.storage.saveFile('attach_test_photo.png', bytes);
    await h.user.saveAttachments(id, [
      AttachmentsCompanion.insert(
        noteId: id,
        kind: 'photo',
        storageKey: 'attach_test_photo.png',
        bytesSize: Value(bytes.length),
      ),
    ]);

    final exported = await PackageService(
      h.user,
      storage: h.deps.storage,
    ).buildPackageBytes([id]);
    final archive = ZipDecoder().decodeBytes(exported);
    expect(
      archive.files.any((f) => f.name == 'media/$id/attach_test_photo.png'),
      isTrue,
    );

    await h.user.deleteNotes([id]);
    expect(await h.user.attachmentsOf(id), isEmpty);

    final count = await PackageService(
      h.user,
      storage: h.deps.storage,
    ).importPackageBytes(exported);
    expect(count, 1);

    final restoredNote = (await h.user.allNotes()).firstWhere(
      (n) => n.body == 'Catatan dengan media',
    );
    final attachments = await h.user.attachmentsOf(restoredNote.id);
    expect(attachments, hasLength(1));
    final restored = await h.deps.storage.readFile(
      attachments.single.storageKey,
    );
    expect(restored, bytes);
  });
}
