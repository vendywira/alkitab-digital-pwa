import 'package:alkitab_pwa/app/theme/tokens.dart';
import 'package:alkitab_pwa/core/services/audio_chapter.dart';
import 'package:alkitab_pwa/core/db/content_db.dart';
import 'package:alkitab_pwa/core/utils/verse_id.dart';
import 'package:alkitab_pwa/features/reader/verse_list.dart';
import 'package:alkitab_pwa/shared/widgets/verse_row.dart' as ui;
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:mobx/mobx.dart' show runInAction;

import 'harness.dart';

void main() {
  testWidgets('judul perikop muncul saat perikop berganti di tengah pasal', (
    tester,
  ) async {
    const rows = [
      VerseRow(
        id: 40005001,
        bookId: 40,
        chapter: 5,
        verse: 1,
        verseText: 'a',
        pericope: 'Ucapan Bahagia',
      ),
      VerseRow(
        id: 40005002,
        bookId: 40,
        chapter: 5,
        verse: 2,
        verseText: 'b',
        pericope: 'Ucapan Bahagia',
      ),
      VerseRow(
        id: 40005003,
        bookId: 40,
        chapter: 5,
        verse: 3,
        verseText: 'c',
        pericope: 'Garam Dunia dan Terang Dunia',
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VerseList(
            verses: rows,
            textScale: 1.5,
            highlightColorOf: (_) => null,
            isSelected: (_) => false,
            onTapVerse: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Ucapan Bahagia'), findsOneWidget);
    final heading = tester.widget<Text>(
      find.text('Garam Dunia dan Terang Dunia'),
    );
    expect(heading.textAlign, TextAlign.center);
    expect(heading.maxLines, null);
    expect(heading.overflow, null);
    expect(heading.style!.fontSize, AppTokens.fs17 * 1.5);
  });

  testWidgets('reader menampilkan Kejadian 1 dan aksi ayat', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    expect(find.text('Kejadian 1'), findsOneWidget);
    expect(
      find.text('Allah Menciptakan Langit dan Bumi serta Isinya'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Pada mulanya Allah menciptakan langit dan bumi.'),
      findsWidgets,
    );

    const verse4 =
        'Allah melihat bahwa terang itu baik, lalu dipisahkan-Nyalah terang itu dari gelap.';
    await tester.tap(find.text(verse4));
    await tester.pumpAndSettle();

    expect(find.text('Kejadian 1:4'), findsOneWidget);
    expect(find.text('Bookmark'), findsOneWidget);

    final before = h.deps.highlights.highlights.length;
    await tester.tap(find.byKey(const Key('swatch-yellow')));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.highlights.length, before + 1);
    expect(
      h.deps.highlights.highlights.any((x) => x.verseId == 1001004),
      isTrue,
    );
  });

  testWidgets('ganti pasal langsung memperbarui layar tanpa pindah tab', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(find.text('Kejadian 1'), findsOneWidget);

    await h.deps.bible.open(43, 3);
    await tester.pumpAndSettle();

    expect(find.text('Yohanes 3'), findsOneWidget);
    expect(
      find.textContaining('Karena begitu besar kasih Allah'),
      findsWidgets,
    );
  });

  testWidgets('tekan lama lalu ketuk ayat lain menyorot rentang', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.longPress(
      find.textContaining('Pada mulanya Allah menciptakan'),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 ayat'), findsOneWidget);

    await tester.tap(find.textContaining('Bumi itu belum berbentuk'));
    await tester.pumpAndSettle();
    expect(find.text('2 ayat'), findsOneWidget);

    await tester.tap(find.byKey(const Key('range-highlight')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('range-swatch-green')));
    await tester.pumpAndSettle();

    final row = h.deps.highlights.highlightAt(1001001);
    expect(row?.verseId, 1001001);
    expect(row?.color, 'green');
    expect(row?.refEndVerseId, 1001002);
    expect(h.deps.highlights.highlightAt(1001002)?.verseId, 1001001);
    expect(find.byKey(const Key('range-highlight')), findsNothing);
  });

  testWidgets('rentang ayat bisa dijadikan satu catatan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final before = h.deps.highlights.notes.length;

    await tester.longPress(
      find.textContaining('Pada mulanya Allah menciptakan'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Berfirmanlah Allah'));
    await tester.pumpAndSettle();
    expect(find.text('3 ayat'), findsOneWidget);

    await tester.tap(find.byKey(const Key('range-note')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kejadian 1:1–3'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('note-body')),
      'Renungan rentang',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.notes.length, before + 1);
    expect(
      h.deps.highlights.notes.any((n) => n.body == 'Renungan rentang'),
      isTrue,
    );
  });

  testWidgets('catatan baru dari aksi ayat tersimpan', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final before = h.deps.highlights.notes.length;

    await tester.tap(find.textContaining('Pada mulanya Allah menciptakan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catatan'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('note-body')), 'Renungan uji');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.notes.length, before + 1);
    expect(find.text('Catatan disimpan'), findsOneWidget);
  });

  testWidgets('bookmark dari aksi ayat tersimpan dan dikonfirmasi', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final before = h.deps.highlights.bookmarks.length;

    await tester.tap(find.textContaining('Pada mulanya Allah menciptakan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();

    expect(h.deps.highlights.bookmarks.length, before + 1);
    expect(find.text('Ayat ditandai sebagai bookmark'), findsOneWidget);
  });

  testWidgets('bookmark menampilkan penanda kecil di ayatnya', (tester) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark), findsNothing);

    await tester.tap(find.textContaining('Pada mulanya Allah menciptakan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark), findsOneWidget);

    // Set bookmark memakai Computed; perubahan data harus membatalkan cache.
    await tester.tap(find.textContaining('Pada mulanya Allah menciptakan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmark'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark), findsNothing);
  });

  testWidgets('rentang ayat bisa dibookmark, penanda di ayat pertama', (
    tester,
  ) async {
    final h = await makeHarness(demo: false);
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.longPress(
      find.textContaining('Pada mulanya Allah menciptakan'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Berfirmanlah Allah'));
    await tester.pumpAndSettle();
    expect(find.text('3 ayat'), findsOneWidget);

    await tester.tap(find.byKey(const Key('range-bookmark')));
    await tester.pumpAndSettle();

    final b = h.deps.highlights.bookmarks.single;
    expect(b.verseId, 1001001);
    expect(b.refEndVerseId, 1001003);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    // Tag untuk bookmark tetap opsional lewat aksi snackbar.
    expect(find.text('Beri tag'), findsOneWidget);
  });

  testWidgets('cubit dua jari mengubah ukuran teks ayat', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(h.deps.settings.textScale, 1.0);

    final a = await tester.startGesture(const Offset(250, 300));
    final b = await tester.startGesture(const Offset(350, 300));
    await tester.pump();
    await a.moveTo(const Offset(150, 300));
    await b.moveTo(const Offset(450, 300));
    await tester.pump();

    expect(h.deps.settings.textScale, greaterThan(1.0));

    await a.up();
    await b.up();
    await tester.pumpAndSettle();

    final row = tester.widget<ui.VerseRow>(find.byType(ui.VerseRow).first);
    expect(row.textScale, h.deps.settings.textScale);
    expect(row.textScale, greaterThan(1.0));
  });

  testWidgets('buka ayat dari sheet menaruh ayat itu di urutan teratas', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    // Tambah ayat supaya daftar pasal cukup panjang untuk digulir.
    for (var n = 6; n <= 80; n++) {
      await h.content
          .into(h.content.verses)
          .insert(
            VersesCompanion.insert(
              id: Value(verseId(1, 1, n)),
              bookId: 1,
              chapter: 1,
              verse: n,
              verseText: 'Ayat uji nomor $n.',
            ),
          );
    }

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ketik'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('pick-input')), 'kej 1:30');
    await tester.pumpAndSettle();

    final open = find.text('Buka Kejadian 1:30');
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();

    expect(find.text('Ayat uji nomor 30.'), findsOneWidget);
    final target = find.byWidgetPredicate(
      (w) => w is ui.VerseRow && w.number == 30,
    );
    // Ayat tujuan tepat di puncak area daftar.
    final listTop = tester.getTopLeft(find.byType(ListView)).dy;
    expect(tester.getTopLeft(target).dy, closeTo(listTop, 1));
    expect(tester.widget<ui.VerseRow>(target).selected, isTrue);
  });

  testWidgets('gulir naik kembali ke pasal sebelumnya memperbarui breadcrumb', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    Future<void> insert(int chapter, int n) => h.content
        .into(h.content.verses)
        .insert(
          VersesCompanion.insert(
            id: Value(verseId(1, chapter, n)),
            bookId: 1,
            chapter: chapter,
            verse: n,
            verseText: 'Pasal $chapter ayat $n. ' * 10,
          ),
        );
    for (var n = 6; n <= 40; n++) {
      await insert(1, n);
    }
    for (var n = 1; n <= 20; n++) {
      await insert(2, n);
    }

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(h.deps.bible.title, 'Kejadian 1');

    final scrollable = find.byType(Scrollable).first;
    final position = tester.state<ScrollableState>(scrollable).position;

    // Turun sampai masuk area pasal 2.
    var guard = 0;
    while (h.deps.bible.chapter != 2 && guard++ < 40) {
      await tester.drag(scrollable, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    expect(h.deps.bible.title, 'Kejadian 2');

    // Naik lagi sampai puncak layar kembali di area pasal 1.
    guard = 0;
    while (position.pixels > 200 && guard++ < 40) {
      await tester.drag(scrollable, const Offset(0, 300));
      await tester.pumpAndSettle();
    }
    expect(h.deps.bible.title, 'Kejadian 1');
  });

  testWidgets('perubahan breadcrumb tidak membangun ulang baris ayat', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final before = tester.widget<ui.VerseRow>(find.byType(ui.VerseRow).first);

    // showChapter dipanggil ~10x/detik saat menggulir antar pasal; hanya
    // breadcrumb yang perlu berubah, bukan seluruh daftar ayat.
    h.deps.bible.showChapter(1, 2);
    await tester.pump();

    expect(find.text('Kejadian 2'), findsOneWidget);
    final after = tester.widget<ui.VerseRow>(find.byType(ui.VerseRow).first);
    expect(identical(before, after), isTrue);
  });

  testWidgets('warna sorotan ikut berubah saat data sorotan berubah', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    ui.VerseRow verseOne() => tester.widget<ui.VerseRow>(
      find.byWidgetPredicate((w) => w is ui.VerseRow && w.number == 1).first,
    );

    await h.deps.highlights.setHighlights([1001001], 'yellow');
    await tester.pump();

    expect(verseOne().highlighted, isTrue);
    expect(verseOne().highlightColor, AppTokens.highlight);

    // Peta warna memakai Computed; perubahan daftar sorotan harus
    // membatalkan cache-nya.
    await h.deps.highlights.setHighlights([1001001], null);
    await tester.pump();

    expect(verseOne().highlighted, isFalse);
  });

  testWidgets('perubahan sorotan tidak membangun ulang daftar ayat', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final before = tester.widget<VerseList>(find.byType(VerseList));
    ui.VerseRow verseOne() => tester.widget<ui.VerseRow>(
      find.byWidgetPredicate((w) => w is ui.VerseRow && w.number == 1).first,
    );

    await h.deps.highlights.setHighlights([1001001], 'yellow');
    await tester.pump();

    final after = tester.widget<VerseList>(find.byType(VerseList));
    expect(identical(before, after), isTrue);
    expect(verseOne().highlighted, isTrue);

    await h.deps.highlights.setHighlights([1001001], null);
    await tester.pump();
    expect(verseOne().highlighted, isFalse);
  });

  testWidgets('perubahan bookmark tidak membangun ulang daftar ayat', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final before = tester.widget<VerseList>(find.byType(VerseList));
    ui.VerseRow verseOne() => tester.widget<ui.VerseRow>(
      find.byWidgetPredicate((w) => w is ui.VerseRow && w.number == 1).first,
    );

    await h.deps.highlights.toggleBookmark(1001001);
    await tester.pump();

    final after = tester.widget<VerseList>(find.byType(VerseList));
    expect(identical(before, after), isTrue);
    expect(verseOne().bookmarked, isTrue);

    await h.deps.highlights.toggleBookmark(1001001);
    await tester.pump();
    expect(verseOne().bookmarked, isFalse);
  });

  testWidgets('chip ukuran teks melayang dan meredup saat diam', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    AnimatedOpacity chip() => tester.widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byKey(const Key('reader-zoom')),
        matching: find.byType(AnimatedOpacity),
      ),
    );

    expect(chip().opacity, 1);
    // Tanpa gerakan: chip jadi transparan.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(chip().opacity, lessThan(0.5));

    // Gulir = ada gerakan: chip tampil lagi.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -100));
    await tester.pump();
    expect(chip().opacity, 1);
  });

  testWidgets('chip nama kitab selebar teksnya, bukan seluruh app bar', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final chip = tester.getRect(find.byKey(const Key('open-picker')));
    // Dulu chip selebar sisa app bar (~700 px) karena dibungkus Expanded.
    expect(chip.width, lessThan(350));
    expect(chip.left, closeTo(16, 2));
  });

  testWidgets('nama kitab tidak terpotong di layar sempit', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    expect(tester.takeException(), null);
    expect(find.text('Kejadian 1'), findsOneWidget);
    final chip = tester.getRect(find.byKey(const Key('open-picker')));
    expect(chip.right, lessThanOrEqualTo(320));
    expect(chip.width, greaterThan(80));
  });

  testWidgets('gulir sampai habis memuat pasal berikutnya', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await h.content
        .into(h.content.verses)
        .insert(
          VersesCompanion.insert(
            id: Value(verseId(1, 2, 1)),
            bookId: 1,
            chapter: 2,
            verse: 1,
            verseText: 'Demikianlah diselesaikan langit dan bumi.',
          ),
        );

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(find.textContaining('Demikianlah diselesaikan'), findsNothing);

    await tester.scrollUntilVisible(
      find.textContaining('Demikianlah diselesaikan'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Demikianlah diselesaikan'), findsOneWidget);
    // Kitab/pasal hanya di breadcrumb atas, tidak diulang di daftar ayat.
    expect(find.text('Kejadian 2'), findsNothing);
  });

  testWidgets('pindah pasal menyeberang ke kitab berikutnya', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await h.deps.bible.open(1, 50);
    await h.deps.bible.openChapter(1);

    expect(h.deps.bible.bookId, 2);
    expect(h.deps.bible.chapter, 1);
    expect(h.deps.bible.title, 'Keluaran 1');

    await h.deps.bible.openChapter(-1);
    expect(h.deps.bible.bookId, 1);
    expect(h.deps.bible.chapter, 50);
  });

  testWidgets('ayat aktif memakai penanda audio', (tester) async {
    const rows = [
      VerseRow(id: 40005001, bookId: 40, chapter: 5, verse: 1, verseText: 'a'),
      VerseRow(id: 40005002, bookId: 40, chapter: 5, verse: 2, verseText: 'b'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VerseList(
            verses: rows,
            activeVerse: 2,
            activeChapter: 5,
            followAudio: false,
            highlightColorOf: (_) => null,
            isSelected: (_) => false,
            onTapVerse: (_) {},
          ),
        ),
      ),
    );
    final active = tester.widget<ui.VerseRow>(find.byType(ui.VerseRow).last);
    expect(active.active, isTrue);
  });

  testWidgets('pergantian ayat audio tidak membangun ulang daftar ayat', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final before = tester.widget<VerseList>(find.byType(VerseList));

    runInAction(() {
      h.deps.audio.activeBookId = 1;
      h.deps.audio.activeChapter = 1;
      h.deps.audio.followAudio = false;
      h.deps.audio.activeVerse = 2;
    });
    await tester.pump();

    // Daftar tidak ikut di-update; hanya baris ayat yang menyorot audio.
    final after = tester.widget<VerseList>(find.byType(VerseList));
    expect(identical(before, after), isTrue);
    final activeRows = tester
        .widgetList<ui.VerseRow>(find.byType(ui.VerseRow))
        .where((r) => r.active);
    expect(activeRows.map((r) => r.number), [2]);
  });

  testWidgets('ikon audio disembunyikan bila terjemahan tanpa audio', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    runInAction(() => h.deps.audio.hasAudio = false);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('open-audio')), findsNothing);
  });

  testWidgets('audio khusus PB hanya muncul di Perjanjian Baru', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    runInAction(() {
      h.deps.audio.hasAudio = true;
      h.deps.audio.hasTimings = true;
      h.deps.audio.audioPl = false;
      h.deps.audio.audioPb = true;
    });
    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();

    // Kejadian = Perjanjian Lama.
    expect(find.byKey(const Key('open-audio')), findsNothing);

    await h.deps.bible.open(40, 1); // Matius
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open-audio')), findsOneWidget);
  });

  testWidgets('audio per kitab: hanya muncul di kitab yang punya audio', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    // Mis. TORAJA: perjanjiannya PB, tetapi audionya baru Matius (40).
    runInAction(() {
      h.deps.audio.hasAudio = true;
      h.deps.audio.hasTimings = true;
      h.deps.audio.audioPl = true;
      h.deps.audio.audioPb = true;
      h.deps.audio.audioBooks = {40};
    });
    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();

    // Kejadian = PL, di luar daftar kitab.
    expect(find.byKey(const Key('open-audio')), findsNothing);

    await h.deps.bible.open(40, 1); // Matius
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open-audio')), findsOneWidget);

    await h.deps.bible.open(45, 1); // Roma
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open-audio')), findsNothing);
  });

  testWidgets('ikon audio app bar membuka sheet pasal aktif', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open-audio')));
    await tester.pumpAndSettle();

    expect(find.text('Kejadian 1 · TB'), findsOneWidget);
  });

  testWidgets('ayat aktif digulir otomatis', (tester) async {
    final rows = [
      for (var n = 1; n <= 80; n++)
        VerseRow(
          id: 40005000 + n,
          bookId: 40,
          chapter: 5,
          verse: n,
          verseText: 'Isi ayat $n. ' * 12,
        ),
    ];
    Widget app(int active) => MaterialApp(
      home: Scaffold(
        body: VerseList(
          verses: rows,
          activeVerse: active,
          activeChapter: 5,
          followAudio: true,
          highlightColorOf: (_) => null,
          isSelected: (_) => false,
          onTapVerse: (_) {},
        ),
      ),
    );

    await tester.pumpWidget(app(1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(app(40));
    await tester.pumpAndSettle();

    final pos = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(pos.pixels, greaterThan(0));
  });

  test('guliran antar pasal tidak menghapus sorotan ayat', () async {
    final h = await makeHarness();
    addTearDown(h.close);

    await h.deps.bible.openVerse(1, 1, 2);
    expect(h.deps.bible.rangeStart, 2);

    // Breadcrumb berpindah ke pasal lain saat guliran transien.
    h.deps.bible.showChapter(2, 1);

    expect(h.deps.bible.rangeStart, 2);
    expect(h.deps.bible.selectionBookId, 1);
    expect(
      h.deps.bible.inRange(
        VerseRow(
          id: verseId(1, 1, 2),
          bookId: 1,
          chapter: 1,
          verse: 2,
          verseText: 'x',
        ),
      ),
      isTrue,
    );
  });

  testWidgets('ayat yang dibuka sebelum layar baca tampil tetap fokus', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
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

    await h.deps.bible.openVerse(1, 1, 30);
    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();

    expect(h.deps.bible.focusVerse, 30);
    final top = tester.getTopLeft(find.text('Isi ayat 30. ' * 12)).dy;
    expect(top, lessThan(200));
  });

  testWidgets('fokus ayat tidak tertukar dengan kitab sebelumnya', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
    Future<void> insert(int book, String name, int n) => h.content
        .into(h.content.verses)
        .insert(
          VersesCompanion.insert(
            id: Value(verseId(book, 1, n)),
            bookId: book,
            chapter: 1,
            verse: n,
            verseText: '$name ayat $n. ' * 10,
          ),
        );
    for (var n = 1; n <= 5; n++) {
      await insert(65, 'Yudas', n);
      await insert(66, 'Wahyu', n);
    }

    // Yudas 1 ikut dimuat di atas Wahyu 1; keduanya bernomor pasal 1.
    await h.deps.bible.openVerse(66, 1, 1);
    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();

    expect(h.deps.bible.focusBookId, 66);
    expect(h.deps.bible.focusChapter, 1);
    final top = tester.getTopLeft(find.text('Wahyu ayat 1. ' * 10)).dy;
    expect(top, lessThan(200));
  });

  testWidgets('sorotan audio tetap walau breadcrumb menunjuk pasal lain', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();
    runInAction(() {
      h.deps.audio.activeBookId = 1;
      h.deps.audio.activeChapter = 1;
      h.deps.audio.followAudio = true;
      h.deps.audio.activeVerse = 2;
    });
    await tester.pumpAndSettle();

    h.deps.bible.showChapter(2, 1);
    await tester.pumpAndSettle();

    final active = tester
        .widgetList<ui.VerseRow>(find.byType(ui.VerseRow))
        .where((r) => r.active);
    expect(active.map((r) => r.number), [2]);
  });

  testWidgets('posisi audio menyorot ayat yang benar', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();

    runInAction(() {
      h.deps.audio.chapterTimings = const [
        VerseTiming(verse: 1, begin: 0, end: 10),
        VerseTiming(verse: 2, begin: 10, end: 20),
      ];
      h.deps.audio.activeBookId = 1;
      h.deps.audio.activeChapter = 1;
      h.deps.audio.followAudio = true;
    });
    h.deps.audio.syncPlayerState(
      processingState: ProcessingState.ready,
      playing: true,
      position: const Duration(seconds: 15),
      duration: const Duration(seconds: 20),
    );
    await tester.pumpAndSettle();

    final row = tester.widget<ui.VerseRow>(find.byType(ui.VerseRow).at(1));
    expect(row.active, isTrue);
  });

  testWidgets('kembali ke tab baca mengejar ayat audio yang sedang aktif', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);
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
    await h.deps.bible.load();

    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();
    runInAction(() {
      h.deps.audio.activeBookId = 1;
      h.deps.audio.activeChapter = 1;
      h.deps.audio.followAudio = true;
      h.deps.audio.activeVerse = 1;
    });
    await tester.pumpAndSettle();

    // Pindah tab: layar baca dilepas, audio terus jalan.
    await tester.pumpWidget(h.app('/cari'));
    await tester.pumpAndSettle();
    runInAction(() => h.deps.audio.activeVerse = 25);

    await tester.pumpWidget(h.app('/baca'));
    await tester.pumpAndSettle();

    expect(find.text('Isi ayat 25. ' * 12), findsOneWidget);
  });

  testWidgets('ayat audio aktif menggulir layar baca', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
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

    await h.deps.bible.load();
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    runInAction(() {
      h.deps.audio.activeBookId = 1;
      h.deps.audio.activeChapter = 1;
      h.deps.audio.followAudio = true;
      h.deps.audio.activeVerse = 1;
    });
    await tester.pumpAndSettle();
    for (final verse in [10, 20, 30]) {
      runInAction(() => h.deps.audio.activeVerse = verse);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Isi ayat $verse. '),
        findsWidgets,
        reason: 'ayat $verse harus terlihat',
      );
    }
    final active = tester
        .widgetList<ui.VerseRow>(find.byType(ui.VerseRow))
        .where((r) => r.active);
    expect(active.map((r) => r.number), contains(30));
    expect(h.deps.audio.followAudio, isTrue);
  });

  testWidgets('buka ayat jauh tidak membangun seluruh pasal', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    for (var n = 1; n <= 150; n++) {
      await h.content
          .into(h.content.verses)
          .insert(
            VersesCompanion.insert(
              id: Value(verseId(1, 2, n)),
              bookId: 1,
              chapter: 2,
              verse: n,
              verseText: 'Ayat uji $n. ' * 8,
              pericope: Value(n % 20 == 1 ? 'Perikop $n' : null),
            ),
          );
    }

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await h.deps.bible.openVerse(1, 2, 120);
    await tester.pumpAndSettle();

    final target = find.byWidgetPredicate(
      (w) => w is ui.VerseRow && w.number == 120,
    );
    expect(target, findsOneWidget);
    final listTop = tester.getTopLeft(find.byType(ListView)).dy;
    expect(tester.getTopLeft(target).dy, closeTo(listTop, 1));
    // Cara lama membangun semua ~150 baris sekaligus. Fokus sekarang hanya
    // membangun baris di sekitar target.
    expect(find.byType(ui.VerseRow).evaluate().length, lessThan(90));
  });

  testWidgets('buka ayat dari pencarian memuat pasal sebelumnya di atas', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    Future<void> insert(int chapter, int n) => h.content
        .into(h.content.verses)
        .insert(
          VersesCompanion.insert(
            id: Value(verseId(1, chapter, n)),
            bookId: 1,
            chapter: chapter,
            verse: n,
            verseText: 'Pasal $chapter ayat $n. ' * 10,
          ),
        );
    for (var n = 1; n <= 5; n++) {
      await insert(2, n);
      await insert(3, n);
    }

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await h.deps.bible.openVerse(1, 3, 1);
    expect(h.deps.bible.focusChapter, 3, reason: 'segera setelah open');
    await tester.pumpAndSettle();

    expect(h.deps.bible.chapter, 3);
    expect(h.deps.bible.verses.first.chapter, 2);
    expect(h.deps.bible.focusChapter, 3);
    expect(h.deps.bible.hasPreviousChapter, isTrue);

    // Gulir terus ke atas: pasal 1 ikut dimuat, lalu berhenti di awal kitab.
    await h.deps.bible.prependPreviousChapter();
    expect(h.deps.bible.verses.first.chapter, 1);
    expect(h.deps.bible.hasPreviousChapter, isFalse);
  });

  testWidgets('tautan rentang menyorot seluruh ayat rentang', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await h.deps.bible.openVerse(1, 1, 1, endVerse: 3);
    await tester.pumpAndSettle();

    expect(h.deps.bible.rangeStart, 1);
    expect(h.deps.bible.rangeEnd, 3);
    final rows = tester.widgetList<ui.VerseRow>(find.byType(ui.VerseRow));
    expect(rows.where((r) => r.selected).map((r) => r.number), [1, 2, 3]);
  });

  testWidgets('tag bisa dibuat dari sheet aksi ayat', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Pada mulanya Allah menciptakan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('verse-tag-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Tag baru'), 'iman');
    await tester.tap(find.text('Buat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('×').last);
    await tester.pumpAndSettle();

    expect(
      h.deps.highlights.tagsByVerse[1001001]!.map((t) => t.name),
      contains('iman'),
    );
    expect(find.text('#iman'), findsOneWidget);
  });

  testWidgets('tag rentang opsional di sheet sorotan, tanpa tombol sendiri', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.longPress(
      find.textContaining('Pada mulanya Allah menciptakan'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bumi itu belum berbentuk'));
    await tester.pumpAndSettle();
    expect(find.text('Kejadian 1:1–2'), findsOneWidget);

    // Tag bukan aksi tersendiri di bar pilihan.
    expect(find.byKey(const Key('range-tag')), findsNothing);

    // Tag opsional ada di sheet sorotan, seperti sheet aksi satu ayat.
    await tester.tap(find.byKey(const Key('range-highlight')));
    await tester.pumpAndSettle();
    expect(find.text('Sorot ayat terpilih'), findsOneWidget);
    expect(find.text('Tag (opsional)'), findsOneWidget);
    expect(find.text('Kelola Tag'), findsNothing);

    await tester.tap(find.text('#janji'));
    await tester.pumpAndSettle();
    for (final id in [1001001, 1001002]) {
      expect(
        h.deps.highlights.tagsByVerse[id]!.map((t) => t.name),
        contains('janji'),
      );
    }

    // Warna dipilih dari sheet yang sama; tag yang sudah dipasang tetap ada.
    await tester.tap(find.byKey(const Key('range-swatch-green')));
    await tester.pumpAndSettle();
    expect(h.deps.highlights.highlightAt(1001001)?.color, 'green');
    expect(find.text('Kelola Tag'), findsNothing);
    for (final id in [1001001, 1001002]) {
      expect(
        h.deps.highlights.tagsByVerse[id]!.map((t) => t.name),
        contains('janji'),
      );
    }
  });

  testWidgets('rentang ayat bisa dibagikan sebagai satu kartu', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.longPress(
      find.textContaining('Pada mulanya Allah menciptakan'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Berfirmanlah Allah'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('range-share')));
    await tester.pumpAndSettle();

    expect(find.text('Bagikan Ayat'), findsOneWidget);
    // Satu kartu memuat referensi rentang dan seluruh teks ayatnya.
    expect(find.textContaining('Kejadian 1:1–3'), findsWidgets);
    expect(
      find.textContaining('Pada mulanya Allah menciptakan'),
      findsWidgets,
    );
    expect(find.textContaining('Berfirmanlah Allah'), findsWidgets);
  });

  testWidgets('opsi Dengar muncul untuk rentang saat audio tersedia', (
    tester,
  ) async {
    final h = await makeHarness();
    addTearDown(h.close);

    runInAction(() {
      h.deps.audio.hasAudio = true;
      h.deps.audio.hasTimings = true;
      h.deps.audio.audioPl = true;
      h.deps.audio.audioPb = true;
    });
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.longPress(
      find.textContaining('Pada mulanya Allah menciptakan'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bumi itu belum berbentuk'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('range-listen')), findsOneWidget);
    expect(find.byKey(const Key('range-share')), findsOneWidget);
  });

  testWidgets('bar pilihan rentang muat di layar sempit', (tester) async {
    final h = await makeHarness();
    addTearDown(h.close);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    await tester.longPress(
      find.textContaining('Pada mulanya Allah menciptakan'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bumi itu belum berbentuk'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), null);
    expect(find.text('Kejadian 1:1–2'), findsOneWidget);
    for (final key in [
      'range-highlight',
      'range-note',
      'range-bookmark',
      'range-commentary',
      'range-share',
      'range-cancel',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
  });
}
