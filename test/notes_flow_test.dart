import 'dart:convert';
import 'dart:typed_data';

import 'package:alkitab_pwa/app/scope.dart';
import 'package:alkitab_pwa/app/theme/tokens.dart';
import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/db/user_db.dart';
import 'package:alkitab_pwa/core/utils/verse_id.dart';
import 'package:alkitab_pwa/core/services/package_service.dart';
import 'package:alkitab_pwa/features/notes/export_sheet.dart';
import 'package:alkitab_pwa/features/notes/note_reference.dart';
import 'package:alkitab_pwa/features/reader/highlight_store.dart';
import 'package:alkitab_pwa/shared/widgets/collection_cards.dart';
import 'package:alkitab_pwa/shared/widgets/note_formatting.dart';
import 'package:alkitab_pwa/features/notes/import_sheet.dart';
import 'package:archive/archive.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  test('judul dan rentang referensi catatan tersimpan', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(
      verseId: 1001003,
      refEndVerseId: 1001005,
      title: 'Renungan pagi',
      body: 'Isi renungan',
    );
    final saved = await h.user.note(id);
    expect(saved!.title, 'Renungan pagi');
    expect(saved.refEndVerseId, 1001005);

    await h.user.saveNote(
      id: id,
      verseId: 1001003,
      title: 'Judul baru',
      body: 'Isi diperbarui',
    );
    final updated = await h.user.note(id);
    expect(updated!.title, 'Judul baru');
    expect(updated.refEndVerseId, isNull);
    expect(updated.body, 'Isi diperbarui');

    expect(
      noteReferenceLabel(
        const {1001001: 'Kejadian 1:1', 1001003: 'Kejadian 1:3'},
        1001001,
        1001003,
      ),
      'Kejadian 1:1–3',
    );
  });

  test('posisi lampiran catatan tersimpan dan ikut diekspor', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(
      verseId: 1001001,
      body: 'baris satu\nbaris dua',
    );
    await h.user.saveAttachments(id, [
      AttachmentsCompanion.insert(
        noteId: id,
        kind: 'photo',
        storageKey: 'foto.jpg',
        position: const Value(10),
      ),
    ]);
    final rows = await h.user.attachmentsOf(id);
    expect(rows.single.position, 10);

    final zip = await PackageService(h.user).buildPackageBytes([id]);
    final archive = ZipDecoder().decodeBytes(zip);
    final json =
        jsonDecode(
              utf8.decode(
                archive.files
                        .firstWhere((f) => f.name == 'catatan.json')
                        .content
                    as List<int>,
              ),
            )
            as Map;
    final note = (json['notes'] as List).single as Map;
    final attachment = (note['attachments'] as List).single as Map;
    expect(attachment['position'], 10);
  });

  testWidgets('lampiran tampil di posisinya saat membaca catatan', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(
      verseId: 1001001,
      body: 'baris satu\nbaris dua',
    );
    await h.user.saveAttachments(id, [
      AttachmentsCompanion.insert(
        noteId: id,
        kind: 'photo',
        storageKey: 'foto.jpg',
        position: const Value(10),
      ),
    ]);
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();

    final foto = find.text('foto.jpg');
    final barisDua = find.textContaining('baris dua');
    expect(foto, findsOneWidget);
    expect(barisDua, findsOneWidget);
    expect(
      tester.getTopLeft(foto).dy,
      lessThan(tester.getTopLeft(barisDua).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('lampiran tampil di posisinya saat mengedit catatan', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final id = await h.user.saveNote(
      verseId: 1001001,
      body: 'baris satu\nbaris dua\nbaris tiga',
    );
    await h.user.saveAttachments(id, [
      AttachmentsCompanion.insert(
        noteId: id,
        kind: 'photo',
        storageKey: 'foto.jpg',
        position: const Value(10),
      ),
    ]);
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    final foto = find.text('foto.jpg');
    final barisDua = find.textContaining('baris dua');
    expect(foto, findsOneWidget);
    expect(
      tester.getTopLeft(foto).dy,
      lessThan(tester.getTopLeft(barisDua).dy),
    );

    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    final rows = await h.user.attachmentsOf(id);
    expect(rows.single.position, 10);
    expect((await h.user.note(id))!.body, 'baris satu\nbaris dua\nbaris tiga');
    expect(tester.takeException(), isNull);
  });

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

  testWidgets('ketuk bookmark di koleksi menggulir ke ayatnya', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await _insertLongChapter(h);
    await h.deps.highlights.toggleBookmark(verseId(1, 1, 30));

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kejadian 1:30'));
    await tester.pumpAndSettle();

    expect(h.deps.bible.focusVerse, 30);
    final top = tester.getTopLeft(find.text('Isi ayat 30. ' * 12)).dy;
    expect(top, lessThan(200));
  });

  testWidgets('bookmark rentang di koleksi menggulir ke ayat pertama', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await _insertLongChapter(h);
    await h.deps.highlights.toggleBookmark(
      verseId(1, 1, 30),
      endVerseId: verseId(1, 1, 35),
    );

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kejadian 1:30–35'));
    await tester.pumpAndSettle();

    expect(h.deps.bible.focusVerse, 30);
    expect(h.deps.bible.rangeEnd, 35);
    final top = tester.getTopLeft(find.text('Isi ayat 30. ' * 12)).dy;
    expect(top, lessThan(200));
  });

  testWidgets('sorotan beberapa ayat tampil sebagai satu kartu rentang', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    await h.deps.highlights.setHighlights([
      verseId(1, 1, 1),
      verseId(1, 1, 2),
      verseId(1, 1, 3),
    ], 'green');

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sorotan'));
    await tester.pumpAndSettle();

    expect(find.byType(HighlightCard), findsOneWidget);
    expect(find.text('Kejadian 1:1–3'), findsOneWidget);
  });

  testWidgets('ketuk sorotan di koleksi menggulir ke ayatnya', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await _insertLongChapter(h);
    await h.deps.highlights.setHighlight(verseId(1, 1, 30), 'yellow');

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sorotan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kejadian 1:30'));
    await tester.pumpAndSettle();

    expect(h.deps.bible.focusVerse, 30);
    final top = tester.getTopLeft(find.text('Isi ayat 30. ' * 12)).dy;
    expect(top, lessThan(200));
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
          switcher: h.deps.switcher,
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
          switcher: h.deps.switcher,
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
          switcher: h.deps.switcher,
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

  testWidgets('lampiran tanpa teks tetap tampil saat membaca catatan', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 1001001, body: '');
    await h.user.saveAttachments(id, [
      AttachmentsCompanion.insert(
        noteId: id,
        kind: 'voice',
        storageKey: 'attach_1_voice-1.webm',
        durationMs: const Value(4200),
      ),
    ]);
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();

    expect(find.text('Rekaman suara'), findsOneWidget);
    expect(find.text('Belum ada isi catatan.'), findsNothing);
  });

  testWidgets('lampiran suara punya timeline dan tombol putar', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 1001001, body: 'Dengan suara');
    await h.user.saveAttachments(id, [
      AttachmentsCompanion.insert(
        noteId: id,
        kind: 'voice',
        storageKey: 'attach_1_voice-1.webm',
        durationMs: const Value(4200),
      ),
    ]);
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();

    expect(find.text('Rekaman suara'), findsOneWidget);
    final slider = tester.widget<Slider>(find.byKey(const Key('voice-slider')));
    expect(slider.max, 4200);
    expect(slider.value, 0);
    expect(find.text('0:00 / 0:04'), findsOneWidget);
  });

  testWidgets('lampiran suara tanpa durasi menampilkan timeline kosong', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 1001001, body: 'Tanpa durasi');
    await h.user.saveAttachments(id, [
      AttachmentsCompanion.insert(
        noteId: id,
        kind: 'voice',
        storageKey: 'attach_2_voice-2.webm',
      ),
    ]);
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();

    expect(find.text('0:00 / —'), findsOneWidget);
    final slider = tester.widget<Slider>(find.byKey(const Key('voice-slider')));
    expect(slider.onChanged, null);
  });

  test(
    'impor memulihkan catatan tanpa teks yang hanya punya lampiran',
    () async {
      final h = await makeHarness(demo: false);
      addTearDown(h.close);

      final id = await h.user.saveNote(verseId: 1001001, body: '');
      final bytes = Uint8List.fromList([9, 8, 7]);
      await h.deps.storage.saveFile('attach_voice_only.mp3', bytes);
      await h.user.saveAttachments(id, [
        AttachmentsCompanion.insert(
          noteId: id,
          kind: 'voice',
          storageKey: 'attach_voice_only.mp3',
          bytesSize: Value(bytes.length),
        ),
      ]);

      final package = PackageService(h.user, storage: h.deps.storage);
      final exported = await package.buildPackageBytes([id]);
      await h.user.deleteNotes([id]);

      final count = await package.importPackageBytes(exported);

      expect(count, 1);
      final notes = await h.user.allNotes();
      expect(notes, hasLength(1));
      final attachments = await h.user.attachmentsOf(notes.single.id);
      expect(attachments, hasLength(1));
      expect(attachments.single.kind, 'voice');
    },
  );

  test('impor ZIP yang sama dua kali tidak menggandakan catatan', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 1001001, body: 'Sekali saja');
    final package = PackageService(h.user, storage: h.deps.storage);
    final exported = await package.buildPackageBytes([id]);
    await h.user.deleteNotes([id]);

    expect(await package.importPackageBytes(exported), 1);
    expect(await package.importPackageBytes(exported), 0);
    expect(await h.user.allNotes(), hasLength(1));
  });

  test('impor ZIP tanpa catatan.json memberi error jelas', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final archive = Archive()
      ..addFile(ArchiveFile('media/1/x.mp3', 3, [1, 2, 3]));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));

    await expectLater(
      PackageService(h.user).importPackageBytes(bytes),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('catatan.json'),
        ),
      ),
    );
  });

  test('referensi catatan tersimpan dan dibaca berurutan', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 0, body: 'Catatan bebas');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 4400413,
        position: const Value(30),
      ),
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        endVerseId: const Value(1001003),
        position: const Value(10),
      ),
    ]);

    final refs = await h.user.referencesOf(id);
    expect(refs.map((r) => r.startVerseId), [1001001, 4400413]);
    expect(refs.first.endVerseId, 1001003);
  });

  test('judul default dari referensi pertama', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 0, body: '');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        position: const Value(0),
      ),
    ]);
    await h.deps.highlights.load();

    final note = (await h.user.allNotes()).first;
    final title = noteDisplayTitle(
      note,
      h.deps.highlights.referencesByNote[id] ?? const [],
      h.deps.highlights.verseLabels,
    );
    expect(title, isNot('Catatan tanpa judul'));
    expect(title, contains('1'));
  });

  test('ekspor impor memulihkan referensi catatan bebas', () async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    final id = await h.user.saveNote(verseId: 0, body: 'Isi');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 4400413,
        position: const Value(3),
      ),
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        endVerseId: const Value(1001003),
        position: const Value(0),
      ),
    ]);
    final pkg = PackageService(h.user, storage: h.deps.storage);
    final zip = await pkg.buildPackageBytes([id]);
    await h.user.deleteNotes([id]);

    expect(await pkg.importPackageBytes(zip), 1);
    final restored = (await h.user.allNotes()).first;
    final refs = await h.user.referencesOf(restored.id);
    expect(refs.map((r) => r.startVerseId), [1001001, 4400413]);
    expect(refs.last.position, 3);
  });

  testWidgets('tab catatan punya tombol tambah catatan bebas', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('add-note-fab')), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-note-fab')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('note-title')), findsOneWidget);
    expect(find.byKey(const Key('insert-note-reference')), findsOneWidget);
  });

  testWidgets('mode baca menampilkan blok referensi firman', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    final id = await h.user.saveNote(verseId: 0, body: 'Penjelasan');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001001,
        position: const Value(0),
      ),
    ]);
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();

    expect(find.byType(NoteReferenceCard), findsOneWidget);
  });

  testWidgets('mode baca memakai indentasi daftar yang sama dengan editor', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    final id = await h.user.saveNote(verseId: 0, body: '• induk\n  1. anak');
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();

    // Penanda level 1 menjorok satu tingkat (16 px) dari penanda level 0,
    // sama seperti parit penanda di mode edit.
    final bullet = tester.getTopLeft(find.text('•'));
    final number = tester.getTopLeft(find.text('1.'));
    expect(number.dx - bullet.dx, AppTokens.space16);
  });

  testWidgets('kartu catatan mengikuti format daftar dan kutipan', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    await h.user.saveNote(verseId: 0, body: '> kutipan\n• butir\n  1. anak');
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();

    expect(find.byType(NoteBodyPreview), findsOneWidget);
    // Penanda daftar memakai parit yang sama dengan mode baca/editor.
    final bullet = tester.getTopLeft(find.text('•'));
    final number = tester.getTopLeft(find.text('1.'));
    expect(number.dx - bullet.dx, AppTokens.space16);
    // Kutipan tampil miring, bukan teks mentah.
    final quoted = tester.widget<RichText>(
      find.text('kutipan', findRichText: true),
    );
    bool hasItalic(InlineSpan span) =>
        span.style?.fontStyle == FontStyle.italic ||
        (span is TextSpan && (span.children?.any(hasItalic) ?? false));
    expect(hasItalic(quoted.text), isTrue);
  });

  testWidgets('warna penanda daftar dalam kutipan sama di mode baca dan edit', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    final id = await h.user.saveNote(
      verseId: 0,
      body: '> • kutipan satu\n>   1. kutipan dua',
    );
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();

    TextStyle styleOf(String marker) =>
        tester.widget<Text>(find.text(marker)).style!;

    final readBullet = styleOf('•');
    final readNumber = styleOf('1.');

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    final editBullet = styleOf('•');
    final editNumber = styleOf('1.');
    expect(editBullet.color, readBullet.color);
    expect(editBullet.fontStyle, readBullet.fontStyle);
    expect(editBullet.fontSize, readBullet.fontSize);
    expect(editNumber.color, readNumber.color);
    expect(editNumber.fontStyle, readNumber.fontStyle);
    expect(editNumber.fontSize, readNumber.fontSize);
  });

  testWidgets('catatan baru dari ayat menaruh referensi di atas isi', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(
      h.app('/catatan/baru?verseId=1001001&endVerseId=1001003'),
    );
    await tester.pumpAndSettle();

    final refY = tester.getTopLeft(find.byType(NoteReferenceCard)).dy;
    final bodyY = tester.getTopLeft(find.byKey(const Key('note-body'))).dy;
    expect(refY, lessThan(bodyY));
  });

  testWidgets('ketuk referensi membuka ayat di puncak layar baca', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    final id = await h.user.saveNote(verseId: 0, body: '');
    await h.user.saveReferences(id, [
      NoteReferencesCompanion.insert(
        noteId: id,
        startVerseId: 1001003,
        position: const Value(0),
      ),
    ]);
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/catatan/$id'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NoteReferenceCard));
    await tester.pumpAndSettle();

    expect(h.deps.bible.focusVerse, 3);
    expect(h.deps.bible.rangeStart, 3);
    expect(h.deps.bible.rangeEnd, 3);
  });

  testWidgets('sisip referensi lewat mode ketik mendukung rentang ayat', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/catatan/baru'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-note-reference')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ketik'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pick-input')), 'Kej 1:1-3');
    await tester.pumpAndSettle();

    final insert = find.textContaining('Sisipkan');
    await tester.ensureVisible(insert);
    await tester.tap(insert);
    await tester.pumpAndSettle();

    expect(find.byType(NoteReferenceCard), findsOneWidget);
    expect(find.textContaining('Kejadian 1:1–3'), findsOneWidget);
  });

  testWidgets('menyisipkan referensi menambah baris baru di bawahnya', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/catatan/baru'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note-body')), 'Isi catatan');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('insert-note-reference')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ketik'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pick-input')), 'Kej 1:1');
    await tester.pumpAndSettle();
    final insert = find.textContaining('Sisipkan');
    await tester.ensureVisible(insert);
    await tester.tap(insert);
    await tester.pumpAndSettle();

    // Baris kosong baru memunculkan segmen kedua di bawah blok.
    expect(find.byKey(const Key('note-body-1')), findsOneWidget);
  });

  testWidgets('lampiran suara bisa dipilih dari file audio', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/catatan/baru'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.attach_file));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rekaman suara'));
    await tester.pumpAndSettle();

    expect(find.text('Rekam suara'), findsOneWidget);
    expect(find.text('Pilih file audio'), findsOneWidget);
  });

  testWidgets('tag diterapkan dan dibuat dari kartu bookmark', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    await h.deps.highlights.toggleBookmark(verseId(1, 1, 4));

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('Kejadian 1:4'),
          matching: find.byType(BookmarkCard),
        ),
        matching: find.text('+ Tag'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('#penciptaan'));
    await tester.pumpAndSettle();
    expect(
      h.deps.highlights.tagsByVerse[verseId(1, 1, 4)]!.map((t) => t.name),
      contains('penciptaan'),
    );

    await tester.enterText(find.widgetWithText(TextField, 'Tag baru'), 'iman');
    await tester.tap(find.text('Buat'));
    await tester.pumpAndSettle();
    expect(
      h.deps.highlights.tagsByVerse[verseId(1, 1, 4)]!.map((t) => t.name),
      containsAll(['penciptaan', 'iman']),
    );

    await tester.tap(find.text('×'));
    await tester.pumpAndSettle();
    expect(find.text('#iman'), findsOneWidget);
  });

  testWidgets('filter tag menyaring sorotan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    final id = await h.deps.highlights.createTag('iman');
    await h.deps.highlights.setVerseTags(verseId(19, 23, 1), [id]);

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sorotan'));
    await tester.pumpAndSettle();
    expect(find.text('Mazmur 23:1'), findsOneWidget);

    await tester.tap(find.text('iman'));
    await tester.pumpAndSettle();
    expect(find.text('Mazmur 23:1'), findsOneWidget);
    expect(find.text('Kejadian 1:3'), findsNothing);
  });

  testWidgets('menambah pilihan catatan memperbarui centang dan hitungan', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    await h.user.saveNote(verseId: 0, body: 'Catatan satu');
    await h.user.saveNote(verseId: 0, body: 'Catatan dua');
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();

    await tester.longPress(find.textContaining('Catatan satu'));
    await tester.pumpAndSettle();
    expect(find.text('1 dipilih'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);

    await tester.tap(find.textContaining('Catatan dua'));
    await tester.pumpAndSettle();
    expect(find.text('2 dipilih'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(2));

    await tester.tap(find.textContaining('Catatan dua'));
    await tester.pumpAndSettle();
    expect(find.text('1 dipilih'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('pindah tab membersihkan pilihan catatan', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    await h.user.saveNote(verseId: 0, body: 'Isi catatan');
    await h.deps.highlights.load();

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(NoteCard).first);
    await tester.pumpAndSettle();
    expect(find.text('1 dipilih'), findsOneWidget);

    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.selectedNoteIds, isEmpty);
    expect(find.textContaining('dipilih'), findsNothing);
  });

  testWidgets('mode pilih bookmark mendukung tandai semua dan hapus', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    await h.deps.highlights.toggleBookmark(verseId(1, 1, 4));
    await h.deps.highlights.toggleBookmark(verseId(19, 23, 1));

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(BookmarkCard).first);
    await tester.pumpAndSettle();
    expect(find.text('1 dipilih'), findsOneWidget);
    expect(find.text('Tandai semua'), findsOneWidget);

    await tester.tap(find.text('Tandai semua'));
    await tester.pumpAndSettle();
    expect(find.text('2 dipilih'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(2));

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(h.deps.highlights.bookmarks, isEmpty);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(h.deps.highlights.bookmarks.length, 2);
  });

  testWidgets('mode pilih sorotan mendukung tandai semua dan hapus', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);
    await h.deps.highlights.setHighlight(verseId(1, 1, 4), 'yellow');
    await h.deps.highlights.setHighlight(verseId(19, 23, 1), 'blue');

    await tester.pumpWidget(h.app('/koleksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sorotan'));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(HighlightCard).first);
    await tester.pumpAndSettle();
    expect(find.text('1 dipilih'), findsOneWidget);

    await tester.tap(find.text('Tandai semua'));
    await tester.pumpAndSettle();
    expect(find.text('2 dipilih'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(2));

    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(h.deps.highlights.highlights, isEmpty);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(h.deps.highlights.highlights.length, 2);
  });
}

/// Cukup ayat panjang untuk membuat guliran nyata (ayat 30 jauh di bawah).
Future<void> _insertLongChapter(Harness h) async {
  for (var n = 6; n <= 40; n++) {
    await h.content
        .into(h.content.verses)
        .insert(
          VersesCompanion.insert(
            id: Value(verseId(1, 1, n)),
            bookId: 1,
            chapter: 1,
            verse: n,
            verseText: 'Isi ayat $n. ' * 12,
          ),
        );
  }
}
