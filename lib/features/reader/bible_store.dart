import 'dart:async';

import 'package:mobx/mobx.dart';

import '../../core/db/content_db.dart';
import '../../core/parser/reference_parser.dart';

part 'bible_store.g.dart';

class BibleStore = _BibleStore with _$BibleStore;

abstract class _BibleStore with Store {
  _BibleStore(this.db);

  ContentDb db;

  @observable
  bool isLoading = false;

  @observable
  String? error;

  final ObservableList<BookRow> books = ObservableList<BookRow>();
  final ObservableList<VerseRow> verses = ObservableList<VerseRow>();
  final ObservableList<VerseRow> searchResults = ObservableList<VerseRow>();

  /// Pasal tetangga yang sudah diambil di latar, maksimal beberapa pasal.
  /// Bukan observable: isinya hanya dipakai saat membuka pasal.
  final Map<String, List<VerseRow>> _chapterCache = {};
  final Map<String, Future<void>> _prefetchJobs = {};

  /// Permintaan buka terbaru; hasil query yang lebih lama diabaikan supaya
  /// geser cepat antar pasal tidak menimpa pasal yang sedang dibuka.
  int _openToken = 0;

  /// Jumlah open() yang masih berjalan. Tidak observable: selama daftar lama
  /// tetap tampil, ganti pasal tidak perlu memicu rebuild layar untuk spinner.
  int _opening = 0;

  static const int _chapterCacheLimit = 10;

  @observable
  int bookId = 1;

  @observable
  int chapter = 1;

  @observable
  String translation = 'TB';

  /// Rentang ayat yang baru dibuka dari referensi (0 = tidak ada).
  @observable
  int rangeStart = 0;

  @observable
  int rangeEnd = 0;

  /// Ayat yang harus dibawa ke urutan teratas layar (0 = tidak ada).
  @observable
  int focusVerse = 0;

  /// Pasal dari [focusVerse]; 0 = pasal mana pun.
  @observable
  int focusChapter = 0;

  /// Kitab dari [focusVerse]; 0 = kitab mana pun.
  @observable
  int focusBookId = 0;

  /// Dinaikkan setiap kali ada permintaan fokus, termasuk untuk ayat yang sama.
  @observable
  int focusToken = 0;

  /// Mode pilih beberapa ayat (tekan lama lalu ketuk ayat lain).
  @observable
  bool multiSelect = false;

  /// Ayat pertama yang dipilih; ketukan berikutnya memperluas rentang.
  @observable
  int selectionAnchor = 0;

  /// Pasal tempat rentang dipilih, supaya ayat bernomor sama di pasal
  /// berikutnya (yang ikut termuat) tidak ikut tersorot.
  @observable
  int selectionBookId = 1;

  @observable
  int selectionChapter = 1;

  /// Sedang memuat pasal berikutnya di bagian bawah daftar.
  @observable
  bool appending = false;

  late final Computed<BookRow?> _currentBook = Computed(() {
    for (final b in books) {
      if (b.id == bookId) return b;
    }
    return null;
  });

  BookRow? get currentBook => _currentBook.value;

  String get title => '${currentBook?.name ?? 'Kejadian'} $chapter';

  List<BookRow>? _initialBooks;
  int? _initialBookId;
  int? _initialChapter;

  /// Muat awal dengan daftar kitab yang sudah diambil bootstrap, supaya tidak
  /// di-query ulang, dan langsung membuka pasal yang dipulihkan sekali saja
  /// (bukan memuat 1:1 lalu segera query pasal lain).
  Future<void> loadInitial(
    List<BookRow> initialBooks, {
    int? openBookId,
    int? openChapter,
  }) {
    _initialBooks = initialBooks;
    _initialBookId = openBookId;
    _initialChapter = openChapter;
    return load();
  }

  @action
  Future<void> load() async {
    final initialBooks = _initialBooks;
    final openBookId = _initialBookId;
    final openChapter = _initialChapter;
    _initialBooks = null;
    _initialBookId = null;
    _initialChapter = null;
    isLoading = true;
    error = null;
    try {
      books
        ..clear()
        ..addAll(initialBooks ?? await db.allBooks());
      translation = (await db.translation())?.abbreviation ?? 'TB';
      if (openBookId != null) {
        final book = books.where((b) => b.id == openBookId).firstOrNull;
        if (book != null) {
          bookId = openBookId;
          chapter = (openChapter ?? 1).clamp(1, book.chapterCount);
        }
      }
      await _loadVerses();
      isLoading = false;
      unawaited(prefetchNeighbors());
    } catch (e) {
      error = e.toString();
      isLoading = false;
    }
  }

  /// Ganti DB konten aktif tanpa reload aplikasi; tetap di pasal yang sama.
  @action
  Future<void> swapContent(ContentDb newDb) async {
    isLoading = true;
    error = null;
    try {
      db = newDb;
      _openToken++;
      _chapterCache.clear();
      _prefetchJobs.clear();
      books
        ..clear()
        ..addAll(await db.allBooks());
      translation = (await db.translation())?.abbreviation ?? 'TB';
      // Pasal yang sama tetap dibuka; kalau di luar jangkauan, open() akan
      // meng-clamp.
      await _loadVerses();
      unawaited(prefetchNeighbors());
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
    }
  }

  @action
  Future<void> open(int newBookId, int newChapter) async {
    final maxChapter =
        books
            .where((b) => b.id == newBookId)
            .map((b) => b.chapterCount)
            .firstOrNull ??
        1;
    bookId = newBookId;
    chapter = newChapter.clamp(1, maxChapter);
    rangeStart = 0;
    rangeEnd = 0;
    focusVerse = 0;
    focusChapter = 0;
    focusBookId = 0;
    multiSelect = false;
    selectionAnchor = 0;
    selectionBookId = bookId;
    selectionChapter = chapter;
    appending = false;
    final token = ++_openToken;
    final targetBook = bookId;
    final targetChapter = chapter;
    final cached = _cachedChapter(targetBook, targetChapter);
    if (cached != null) {
      // Pasal sudah di-prefetch: tampil seketika tanpa menunggu query.
      verses
        ..clear()
        ..addAll(cached);
      isLoading = false;
      unawaited(prefetchNeighbors());
      return;
    }
    // Spinner hanya saat layar benar-benar kosong. Kalau daftar lama masih
    // tampil, jangan set isLoading: itu memicu satu rebuild penuh ekstra dan
    // membuat chip zoom berkedip saat pasal diganti.
    final showLoading = verses.isEmpty;
    if (showLoading) isLoading = true;
    _opening++;
    try {
      final rows = await _chapterRows(targetBook, targetChapter);
      if (token != _openToken) return;
      verses
        ..clear()
        ..addAll(rows);
    } finally {
      _opening--;
      if (token == _openToken && showLoading) isLoading = false;
    }
    if (token == _openToken) unawaited(prefetchNeighbors());
  }

  /// Pindah `delta` pasal, menyeberang ke kitab berikutnya/sebelumnya.
  @action
  Future<void> openChapter(int delta) async {
    final target = _shift(bookId, chapter, delta);
    if (target == null) return;
    await open(target.$1, target.$2);
  }

  /// Muat pasal setelah ayat terakhir yang sedang tampil (lanjutan gulir).
  @action
  Future<bool> appendNextChapter() async {
    if (_opening > 0 || isLoading || appending || verses.isEmpty) return false;
    final last = verses.last;
    final target = _shift(last.bookId, last.chapter, 1);
    if (target == null) return false;
    appending = true;
    try {
      final more = await _chapterRows(target.$1, target.$2);
      if (more.isEmpty) return false;
      verses.addAll(more);
      return true;
    } catch (_) {
      return false;
    } finally {
      appending = false;
    }
  }

  /// Muat pasal sebelum ayat pertama yang sedang tampil (gulir ke atas).
  @action
  Future<bool> prependPreviousChapter() async {
    if (_opening > 0 || isLoading || appending || verses.isEmpty) return false;
    final first = verses.first;
    final target = _shift(first.bookId, first.chapter, -1);
    if (target == null) return false;
    appending = true;
    try {
      final before = await _chapterRows(target.$1, target.$2);
      if (before.isEmpty) return false;
      verses.insertAll(0, before);
      return true;
    } catch (_) {
      return false;
    } finally {
      appending = false;
    }
  }

  /// Apakah masih ada pasal sebelum yang pertama dimuat.
  bool get hasPreviousChapter {
    if (verses.isEmpty) return false;
    final first = verses.first;
    return _shift(first.bookId, first.chapter, -1) != null;
  }

  /// Apakah masih ada pasal setelah yang terakhir dimuat.
  bool get hasNextChapter {
    if (verses.isEmpty) return false;
    final last = verses.last;
    return _shift(last.bookId, last.chapter, 1) != null;
  }

  /// Perbarui judul/breadcrumb saat guliran masuk ke pasal berikutnya.
  @action
  void showChapter(int newBookId, int newChapter) {
    if (newBookId == bookId && newChapter == chapter) return;
    bookId = newBookId;
    chapter = newChapter;
    // Hanya breadcrumb yang berubah. Rentang/fokus jangan direset di sini:
    // guliran transien saat prepend bisa terjadi sebelum ayat target sempat
    // dibawa ke atas, dan reset akan menghapus sorotan pencarian/pemutar.
  }

  /// Pasal berikutnya, lintas kitab; null di akhir Alkitab.
  (int, int)? nextChapter(int bookId, int chapter) =>
      _shift(bookId, chapter, 1);

  /// Pasal sebelumnya, lintas kitab; null di awal Alkitab.
  (int, int)? previousChapter(int bookId, int chapter) =>
      _shift(bookId, chapter, -1);

  /// `PL`/`PB` untuk kitab [bookId].
  String testamentOf(int bookId) =>
      books
          .where((b) => b.id == bookId)
          .map((b) => b.testament)
          .firstOrNull ??
      'PL';

  /// Judul pasal untuk metadata media, mis. "Kejadian 1".
  String chapterTitle(int bookId, int chapter) {
    final name = books
        .where((b) => b.id == bookId)
        .map((b) => b.name)
        .firstOrNull;
    return '${name ?? 'Alkitab'} $chapter';
  }

  /// Pasal `delta` langkah dari posisi tertentu, lintas kitab.
  (int, int)? _shift(int fromBookId, int fromChapter, int delta) {
    var index = books.indexWhere((b) => b.id == fromBookId);
    if (index < 0) return null;
    var book = books[index];
    var chapter = fromChapter + delta;
    while (chapter < 1 || chapter > book.chapterCount) {
      index += chapter < 1 ? -1 : 1;
      if (index < 0 || index >= books.length) return null;
      book = books[index];
      chapter = chapter < 1 ? book.chapterCount : 1;
    }
    return (book.id, chapter);
  }

  /// Buka satu ayat (atau rentang) dari tautan/sheet Pilih Ayat, sorot, lalu
  /// gulir ke paling atas.
  @action
  Future<void> openVerse(
    int newBookId,
    int newChapter,
    int verse, {
    int? endVerse,
  }) async {
    await open(newBookId, newChapter);
    // Pasal sebelumnya ikut dimuat di atas agar bisa digulir ke belakang.
    await prependPreviousChapter();
    final end = endVerse != null && endVerse >= verse ? endVerse : verse;
    rangeStart = verse;
    rangeEnd = end;
    _focusOn(verse);
  }

  /// Buka kembali posisi baca terakhir: pasal [chapter] kitab [bookId], gulir
  /// ke ayat [verse]. Tidak menyorot ayat, beda dengan [openVerse].
  @action
  Future<void> reopenAt(int bookId, int chapter, int verse) async {
    final book = books.where((b) => b.id == bookId).firstOrNull;
    if (book == null) return;
    final targetChapter = chapter.clamp(1, book.chapterCount);
    // load() bisa sudah memuat pasal ini; jangan query ulang hanya untuk fokus.
    if (this.bookId != bookId || this.chapter != targetChapter) {
      await open(bookId, targetChapter);
    }
    await prependPreviousChapter();
    if (verse > 0) _focusOn(verse);
  }

  /// Mulai pilih rentang dari satu ayat (tekan lama).  @action
  void startSelection(int verse, {int? bookId, int? chapter}) {
    multiSelect = true;
    selectionAnchor = verse;
    selectionBookId = bookId ?? this.bookId;
    selectionChapter = chapter ?? this.chapter;
    rangeStart = verse;
    rangeEnd = verse;
  }

  /// Perluas rentang sampai ayat yang diketuk.
  @action
  void extendSelection(int verse, {int? bookId, int? chapter}) {
    if (!multiSelect || selectionAnchor == 0) return;
    if ((bookId ?? this.bookId) != selectionBookId ||
        (chapter ?? this.chapter) != selectionChapter) {
      return;
    }
    rangeStart = verse < selectionAnchor ? verse : selectionAnchor;
    rangeEnd = verse > selectionAnchor ? verse : selectionAnchor;
  }

  /// Apakah ayat termasuk rentang/sorotan yang sedang aktif.
  bool inRange(VerseRow verse) =>
      rangeEnd > 0 &&
      verse.bookId == selectionBookId &&
      verse.chapter == selectionChapter &&
      verse.verse >= rangeStart &&
      verse.verse <= rangeEnd;

  @action
  void clearSelection() {
    multiSelect = false;
    selectionAnchor = 0;
    rangeStart = 0;
    rangeEnd = 0;
  }

  @action
  void _focusOn(int verse) {
    focusVerse = verse;
    focusChapter = chapter;
    focusBookId = bookId;
    focusToken++;
  }

  /// Ambil dulu, baru ganti: selama query berjalan daftar lama tetap tampil,
  /// jadi ganti pasal tidak berkedip kosong/spinner.
  @action
  Future<void> _loadVerses() async {
    final rows = await _chapterRows(bookId, chapter);
    verses
      ..clear()
      ..addAll(rows);
  }

  String _chapterKey(int bookId, int chapter) => '$bookId:$chapter';

  /// Pasal dari cache (kalau ada); urutan pemakaian diperbarui agar pasal yang
  /// baru dibaca tidak cepat terbuang.
  List<VerseRow>? _cachedChapter(int bookId, int chapter) {
    final key = _chapterKey(bookId, chapter);
    final rows = _chapterCache.remove(key);
    if (rows != null) _chapterCache[key] = rows;
    return rows;
  }

  void _rememberChapter(int bookId, int chapter, List<VerseRow> rows) {
    final key = _chapterKey(bookId, chapter);
    _chapterCache
      ..remove(key)
      ..[key] = rows;
    while (_chapterCache.length > _chapterCacheLimit) {
      _chapterCache.remove(_chapterCache.keys.first);
    }
  }

  /// Cache hanya diisi oleh prefetch, bukan oleh setiap pembacaan: pasal yang
  /// sedang dibuka selalu diambil dari DB supaya isinya tidak pernah basi.
  Future<List<VerseRow>> _chapterRows(int bookId, int chapter) async {
    final cached = _cachedChapter(bookId, chapter);
    if (cached != null) return cached;
    return db.chapterVerses(bookId, chapter);
  }

  /// Ambil pasal sebelum dan sesudah pasal aktif di latar supaya pindah pasal
  /// langsung tampil dari cache. Gagal di sini tidak mengganggu pembacaan.
  Future<void> prefetchNeighbors() async {
    if (books.isEmpty) return;
    final targets = [
      _shift(bookId, chapter, 1),
      _shift(bookId, chapter, -1),
    ];
    // Satu per satu, bukan bersamaan: dua query sekaligus saat pasal baru
    // selesai dibuka menambah beban tepat di frame transisi.
    for (final target in targets) {
      if (target == null) continue;
      await _prefetchChapter(target.$1, target.$2);
    }
  }

  Future<void> _prefetchChapter(int bookId, int chapter) {
    final key = _chapterKey(bookId, chapter);
    if (_chapterCache.containsKey(key)) return Future.value();
    final inFlight = _prefetchJobs[key];
    if (inFlight != null) return inFlight;
    final dbAtStart = db;
    final job = () async {
      try {
        final rows = await dbAtStart.chapterVerses(bookId, chapter);
        // Pasal kosong tidak perlu di-cache; query ulang nanti sangat murah.
        if (rows.isNotEmpty && identical(db, dbAtStart)) {
          _rememberChapter(bookId, chapter, rows);
        }
      } catch (_) {
        // Prefetch gagal bukan error pengguna; pasal dimuat normal nanti.
      } finally {
        _prefetchJobs.remove(key);
      }
    }();
    _prefetchJobs[key] = job;
    return job;
  }

  @action
  Future<void> search(String query) async {
    final q = query.trim();
    if (q.length < 2) {
      searchResults.clear();
      return;
    }
    searchResults
      ..clear()
      ..addAll(await db.searchVerses(q));
  }

  Future<List<VerseRow>> resolve(VerseRef ref, {int limit = 31}) async {
    final name = resolveBookName(ref.bookQuery);
    final book = books.where((b) => b.name == name).firstOrNull;
    if (book == null) return const [];
    final all = await db.chapterVerses(book.id, ref.chapter);
    if (ref.wholeChapter) return all;
    return all
        .where((v) => v.verse >= ref.startVerse && v.verse <= ref.endVerse)
        .take(limit)
        .toList();
  }

  @action
  Future<void> openReference(VerseRef ref) async {
    final name = resolveBookName(ref.bookQuery);
    final book = books.where((b) => b.name == name).firstOrNull;
    if (book == null) return;
    await open(book.id, ref.chapter);
    await prependPreviousChapter();
    rangeStart = ref.wholeChapter ? 0 : ref.startVerse;
    rangeEnd = ref.wholeChapter ? 0 : ref.endVerse;
    // Fokus ke ayat awal pasal ini supaya tidak mendarat di pasal sebelumnya.
    _focusOn(ref.wholeChapter ? 1 : ref.startVerse);
  }
}
