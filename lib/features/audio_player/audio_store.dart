import 'dart:async';

import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:mobx/mobx.dart';

import '../../core/services/audio_chapter.dart';
import '../../core/services/audio_chapter_service.dart';
import '../../core/services/audio_service.dart';
import '../../core/services/media_session.dart';
import '../../core/services/wake_lock.dart';
import '../reader/verse_audio.dart';

part 'audio_store.g.dart';

class AudioStore = _AudioStore with _$AudioStore implements VerseAudio;

abstract class _AudioStore with Store {
  _AudioStore(
    this.service, {
    this.chapters,
    this.nextChapterOf,
    this.previousChapterOf,
    this.chapterTitleOf,
    this.testamentOfBook,
    this.onChapterAdvanced,
  });

  /// `PL`/`PB` untuk sebuah kitab, untuk batasi audio.
  final String Function(int bookId)? testamentOfBook;

  /// Pasal setelah [bookId]/[chapter], lintas kitab (null = akhir Alkitab).
  final (int, int)? Function(int bookId, int chapter)? nextChapterOf;

  /// Pasal sebelum [bookId]/[chapter], lintas kitab (null = awal Alkitab).
  final (int, int)? Function(int bookId, int chapter)? previousChapterOf;

  /// Judul pasal untuk metadata media, mis. "Kejadian 1".
  final String Function(int bookId, int chapter)? chapterTitleOf;

  /// Dipanggil setelah auto-lanjut agar layar baca ikut pindah pasal.
  final void Function(int bookId, int chapter)? onChapterAdvanced;

  /// Terjemahan aktif untuk unduhan/auto-lanjut.
  String _translationId = 'tb';

  String _karaokeVersion = '';

  bool _advancing = false;

  /// Unduhan pasal berikutnya di latar belakang.
  Future<void>? _prefetchFuture;

  /// Unduhan pasal yang sedang berjalan, agar tidak dobel.
  final Map<String, Future<bool>> _preparing = {};

  /// Batas akhir pemutaran satu ayat (detik); 0 = seluruh pasal.
  double _limitEnd = 0;

  int _limitVerse = 0;

  /// Dipanggil setelah app jalan; tes tidak perlu plugin audio.
  void init() {
    setMediaActionHandler(_onMediaAction);
    _subs.add(
      service.player.positionStream.listen((p) {
        // Event-driven: terapkan posisi dengan throttle ringan agar tidak
        // memicu rebuild/sync terlalu sering pada browser yang melaporkan
        // posisi sangat rapat. Saat memutar satu ayat, tetap langsung.
        final now = DateTime.now().millisecondsSinceEpoch;
        if (!_shouldApplyPosition(now)) return;
        _lastApplyMs = now;
        runInAction(() => _applyPosition(p));
      }),
    );
    _subs.add(
      service.player.durationStream.listen((d) {
        runInAction(() => duration = d ?? Duration.zero);
      }),
    );
    _subs.add(
      service.player.playerStateStream.listen((s) {
        syncPlayerState(
          processingState: s.processingState,
          playing: s.playing,
          position: position,
          duration: duration,
        );
      }),
    );
    // Fallback polling lebih lambat: hanya untuk browser yang jarang
    // mengirim positionStream. Throttle tetap berlaku.
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!playing) return;
      final p = service.player.position;
      if (p == position) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!_shouldApplyPosition(now)) return;
      _lastApplyMs = now;
      runInAction(() => _applyPosition(p));
    });
  }

  /// Aksi dari notifikasi media / tombol headset.
  void _onMediaAction(String action) {
    switch (action) {
      case 'play':
        if (!playing) {
          if (completed) {
            unawaited(service.replay());
          } else {
            unawaited(toggle());
          }
        }
        break;
      case 'pause':
      case 'stop':
        if (playing) unawaited(toggle());
        break;
      case 'nexttrack':
        unawaited(_advanceIfPossible());
        break;
      case 'previoustrack':
        unawaited(_previousIfPossible());
        break;
    }
  }

  Future<void> _previousIfPossible() async {
    final prev = previousChapterOf?.call(activeBookId, activeChapter);
    if (prev == null) return;
    await playChapter(
      translationId: _translationId,
      bookId: prev.$1,
      chapter: prev.$2,
    );
  }

  void _publishMedia({int verse = 0}) {
    final title =
        chapterTitleOf?.call(activeBookId, activeChapter) ?? 'Alkitab';
    setMediaSession(
      title: verse > 0 ? '$title:$verse' : title,
      artist: 'Audio Alkitab',
    );
  }

  void _applyPosition(Duration p) {
    position = p;
    if (_limitEnd > 0 && p.inMilliseconds / 1000.0 >= _limitEnd) {
      // Selesai membaca satu ayat: berhenti dan pertahankan sorotan.
      final keep = _limitVerse;
      _limitEnd = 0;
      _limitVerse = 0;
      activeVerse = keep;
      unawaited(service.pause());
      return;
    }
    _syncActiveVerse(p);
  }

  /// Selaraskan state UI dari event pemutar.
  ///
  /// just_audio web mengunci `processingState` di `completed` setelah audio
  /// habis dan tidak kembali ke `ready` saat seek/play; `playing` juga tetap
  /// true. Karena itu "selesai" disimpulkan dari posisi, bukan status saja.
  /// Pemutar dinormalkan dengan `pause()` supaya `toggle()` berikutnya
  /// memutar, bukan menjeda.
  @action
  void syncPlayerState({
    required ProcessingState processingState,
    required bool playing,
    required Duration position,
    required Duration duration,
  }) {
    this.duration = duration;
    final ended =
        processingState == ProcessingState.completed &&
        (duration <= Duration.zero ||
            position >= duration - const Duration(milliseconds: 250));
    this.position = ended && duration > Duration.zero ? duration : position;
    _syncActiveVerse(this.position);
    completed = ended;
    if (ended) {
      _limitEnd = 0;
      _limitVerse = 0;
    }
    final nextPlaying = playing && !ended;
    if (nextPlaying != this.playing) {
      this.playing = nextPlaying;
      // Layar tetap menyala selama audio dibacakan.
      setWakeLock(nextPlaying);
      setMediaSession(state: nextPlaying ? 'playing' : 'paused');
    }
    if (ended && playing) unawaited(service.pause());
    if (ended && activeBookId > 0) unawaited(_advanceIfPossible());
  }

  /// Lanjut otomatis ke pasal berikutnya; unduh dulu bila belum ada cache.
  Future<void> _advanceIfPossible() async {
    if (_advancing) return;
    final next = nextChapterOf?.call(activeBookId, activeChapter);
    final service = chapters;
    if (next == null || service == null) return;
    _advancing = true;
    try {
      // Tunggu prefetch yang mungkin masih berjalan agar tidak unduh dua kali.
      await _prefetchFuture;
      await playChapter(
        translationId: _translationId,
        bookId: next.$1,
        chapter: next.$2,
      );
      if (activeBookId == next.$1 && activeChapter == next.$2) {
        onChapterAdvanced?.call(next.$1, next.$2);
      }
    } finally {
      _advancing = false;
    }
  }

  /// Unduh pasal berikutnya diam-diam supaya siap saat pasal ini habis.
  void _startPrefetch() {
    if (_prefetchFuture != null) return;
    final next = nextChapterOf?.call(activeBookId, activeChapter);
    final service = chapters;
    if (next == null || service == null || audioId.isEmpty) return;
    _prefetchFuture = _prefetch(next.$1, next.$2, service);
  }

  Future<void> _prefetch(
    int bookId,
    int chapter,
    AudioChapterService service,
  ) async {
    try {
      if (await service.isCached(
        audioId: audioId,
        bookId: bookId,
        chapter: chapter,
      )) {
        return;
      }
      await service.downloadChapter(
        audioId: audioId,
        karaokeVersion: _karaokeVersion,
        bookId: bookId,
        chapter: chapter,
      );
    } catch (_) {
      // Offline atau gagal: auto-lanjut akan mencoba lagi saat pasal habis.
    } finally {
      _prefetchFuture = null;
    }
  }

  void _syncActiveVerse(Duration p) {
    activeVerse = verseAt(p, chapterTimings) ?? 0;
  }

  @action
  void setFollowAudio(bool value) => followAudio = value;

  @action
  void resumeFollowing() => followAudio = true;

  @action
  void recenter() => recenterToken++;

  final AudioService service;

  /// Layanan pasal audio; null pada tes yang tidak menguji unduhan.
  final AudioChapterService? chapters;

  /// Audio id versi yang sedang dipakai.
  String audioId = '';

  List<VerseTiming> chapterTimings = const [];

  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _ticker;

  /// Throttle penerapan posisi audio (ms) agar UI tidak rebuild terlalu sering.
  static const int _positionThrottleMs = 150;
  int _lastApplyMs = 0;

  bool _shouldApplyPosition(int nowMs) {
    // Saat memutar satu ayat, batas akhir harus dipantau tanpa delay.
    if (_limitEnd > 0) return true;
    return nowMs - _lastApplyMs >= _positionThrottleMs;
  }

  @observable
  bool playing = false;

  /// Pemutaran sudah mencapai akhir; menekan putar harus mengulang dari awal.
  @observable
  bool completed = false;

  @observable
  Duration position = Duration.zero;

  @observable
  Duration duration = Duration.zero;

  @observable
  double speed = 1;

  @observable
  String? error;

  /// Kunci media yang sedang dimuat, agar kartu lampiran tahu statusnya.
  @observable
  String? currentKey;

  /// Ayat yang sedang dibacakan pada pasal aktif (0 = tidak ada).
  @observable
  int activeVerse = 0;

  /// Daftar ayat menggulir mengikuti audio.
  @observable
  bool followAudio = true;

  /// Terjemahan aktif punya sumber audio.
  @observable
  bool hasAudio = false;

  /// Audio punya timing per ayat (sorotan/gulir mengikuti bacaan).
  @observable
  bool hasTimings = false;

  /// Audio tersedia untuk Perjanjian Lama / Baru.
  @observable
  bool audioPl = true;
  @observable
  bool audioPb = true;

  /// Kitab yang punya audio; kosong = semua kitab di perjanjian yang didukung.
  @observable
  Set<int> audioBooks = const {};

  bool supportsTestament(String? testament) =>
      testament == 'PB' ? audioPb : audioPl;

  /// Batasi per kitab bila sumber audio tidak merata (mis. TORAJA hanya
  /// Matius); tanpa daftar kitab, cukup perjanjian.
  bool supportsBook(int bookId, String? testament) => audioBooks.isNotEmpty
      ? audioBooks.contains(bookId)
      : supportsTestament(testament);

  static Set<int> _booksOf(String raw) {
    final books = <int>{};
    for (final part in raw.split(',')) {
      final book = int.tryParse(part.trim());
      if (book != null) books.add(book);
    }
    return books;
  }

  @observable
  bool downloading = false;

  @observable
  double downloadProgress = 0;

  @observable
  int activeBookId = 0;

  @observable
  int activeChapter = 0;

  /// Dinaikkan saat pengguna menutup sheet audio, agar daftar kembali ke
  /// ayat yang sedang dibacakan.
  @observable
  int recenterToken = 0;

  /// Muat media tanpa memutar; dipakai saat pengguna menggeser timeline.
  /// Durasi asli baru terisi dari `durationStream` setelah ini selesai.
  @action
  Future<void> loadKey(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async {
    error = null;
    if (currentKey == key) return;
    position = Duration.zero;
    this.duration = Duration.zero;
    completed = false;
    try {
      final url = await service.storage.getMediaUrl(
        key,
        mime: mime,
        duration: duration,
      );
      if (url.isEmpty) {
        error = 'Audio belum ada di perangkat ini.';
        return;
      }
      await service.loadUrl(url);
      currentKey = key;
    } catch (e) {
      error = 'Audio tidak bisa dimuat.';
    }
  }

  /// Putar audio dari storage lokal (paket audio pasal atau rekaman catatan).
  @action
  Future<void> playKey(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async {
    await loadKey(key, mime: mime, duration: duration);
    if (error != null || currentKey != key) return;
    // `play()` baru selesai saat audio berhenti; jangan tunggu.
    unawaited(service.resume());
  }

  /// Putar/jeda satu media; media lain otomatis diganti.
  @action
  Future<void> toggleKey(
    String key, {
    required String mime,
    Duration? duration,
  }) async {
    if (currentKey != key) {
      await loadKey(key, mime: mime, duration: duration);
      if (error != null || currentKey != key) return;
      unawaited(service.resume());
      return;
    }
    // WebM hasil rekaman tidak punya durasi, jadi akhir pemutaran hanya bisa
    // diketahui dari status pemutar, bukan dari `position >= duration`.
    if (completed ||
        (this.duration > Duration.zero && position >= this.duration)) {
      // Event state dari just_audio masih membawa processingState `completed`
      // sesaat setelah replay; posisi harus sudah 0 supaya tidak dianggap
      // selesai lagi dan langsung dijeda.
      completed = false;
      position = Duration.zero;
      await service.replay();
      return;
    }
    if (playing) {
      unawaited(service.pause());
    } else {
      unawaited(service.playFrom(position));
    }
  }

  @action
  Future<void> seekTo(Duration target) async {
    if (currentKey == null) return;
    final clamped = target < Duration.zero ? Duration.zero : target;
    // Seek berarti pengguna keluar dari kondisi selesai; tombol play harus
    // melanjutkan dari posisi ini, bukan replay dari awal.
    completed = false;
    position = clamped;
    _syncActiveVerse(clamped);
    await service.seek(clamped);
  }

  /// Perbarui apakah terjemahan aktif punya audio.
  @action
  Future<void> refreshAvailability(String translationId) async {
    final service = chapters;
    if (service == null) {
      hasAudio = false;
      hasTimings = false;
      return;
    }
    try {
      final source = await service.sourceFor(translationId);
      hasAudio = source != null;
      hasTimings = source?.hasTimings ?? false;
      final testaments = source?.testaments.split(',') ?? const ['PL', 'PB'];
      audioPl = testaments.contains('PL');
      audioPb = testaments.contains('PB');
      audioBooks = _booksOf(source?.books ?? '');
    } catch (_) {
      hasAudio = false;
      hasTimings = false;
      audioPl = true;
      audioPb = true;
      audioBooks = const {};
    }
  }

  /// Pastikan mp3 + timing pasal ada di perangkat; unduh sekali bila belum.
  /// Panggilan ganda untuk pasal yang sama memakai unduhan yang sama.
  @action
  Future<bool> prepareChapter({
    required String translationId,
    required int bookId,
    required int chapter,
  }) {
    final key = '$translationId:$bookId:$chapter';
    final existing = _preparing[key];
    if (existing != null) return existing;
    final future = _prepareChapter(
      translationId: translationId,
      bookId: bookId,
      chapter: chapter,
    );
    _preparing[key] = future;
    return future.whenComplete(() => _preparing.remove(key));
  }

  Future<bool> _prepareChapter({
    required String translationId,
    required int bookId,
    required int chapter,
  }) async {
    error = null;
    _translationId = translationId;
    final service = chapters;
    if (service == null) {
      error = 'Audio pasal belum tersedia.';
      return false;
    }
    final source = await service.sourceFor(translationId);
    if (source == null) {
      error = 'Terjemahan ini belum punya audio.';
      return false;
    }
    hasAudio = true;
    hasTimings = source.hasTimings;
    final testaments = source.testaments.split(',');
    audioPl = testaments.contains('PL');
    audioPb = testaments.contains('PB');
    audioBooks = _booksOf(source.books);
    final testament = testamentOfBook?.call(bookId);
    if (testament != null && !supportsBook(bookId, testament)) {
      error = audioBooks.isNotEmpty
          ? 'Audio untuk kitab ini belum tersedia.'
          : testament == 'PB'
          ? 'Audio hanya tersedia di Perjanjian Baru.'
          : 'Audio hanya tersedia di Perjanjian Lama.';
      return false;
    }
    audioId = source.audioId;
    _karaokeVersion = source.karaokeVersion;
    final cached =
        await service.isCached(
          audioId: source.audioId,
          bookId: bookId,
          chapter: chapter,
        )
        ? await service.loadCached(
            audioId: source.audioId,
            bookId: bookId,
            chapter: chapter,
          )
        : null;
    if (cached != null) {
      chapterTimings = cached.verses;
      return true;
    }
    downloading = true;
    downloadProgress = 0;
    try {
      final data = await service.downloadChapter(
        audioId: source.audioId,
        karaokeVersion: source.karaokeVersion,
        bookId: bookId,
        chapter: chapter,
        onProgress: (p) => downloadProgress = p,
      );
      chapterTimings = data.verses;
      return true;
    } catch (_) {
      error = 'Audio gagal diunduh. Periksa koneksi.';
      return false;
    } finally {
      downloading = false;
    }
  }

  @action
  Future<void> playChapter({
    required String translationId,
    required int bookId,
    required int chapter,
  }) async {
    if (!await prepareChapter(
      translationId: translationId,
      bookId: bookId,
      chapter: chapter,
    )) {
      return;
    }
    activeBookId = bookId;
    activeChapter = chapter;
    followAudio = true;
    _limitEnd = 0;
    _limitVerse = 0;
    activeVerse = verseAt(Duration.zero, chapterTimings) ?? 0;
    _publishMedia();
    await playKey(AudioChapterService.audioKey(audioId, bookId, chapter));
    _startPrefetch();
  }

  /// Putar satu ayat atau rentang ayat: mulai di ayat [verse] dan berhenti
  /// setelah ayat [endVerse] (default: ayat itu sendiri).
  @action
  Future<void> playVerse({
    required String translationId,
    required int bookId,
    required int chapter,
    required int verse,
    int? endVerse,
  }) async {
    if (!await prepareChapter(
      translationId: translationId,
      bookId: bookId,
      chapter: chapter,
    )) {
      return;
    }
    final timing = chapterTimings.where((t) => t.verse == verse).firstOrNull;
    if (timing == null) {
      error = 'Ayat ini tidak punya timing audio.';
      return;
    }
    final last = endVerse ?? verse;
    final lastTiming = chapterTimings
        .where((t) => t.verse == last)
        .firstOrNull;
    activeBookId = bookId;
    activeChapter = chapter;
    followAudio = true;
    _limitVerse = last;
    _limitEnd = lastTiming?.end ?? timing.end;
    _publishMedia(verse: verse);
    final key = AudioChapterService.audioKey(audioId, bookId, chapter);
    if (currentKey != key) {
      await loadKey(key);
      if (currentKey != key) return;
    }
    await seekTo(Duration(milliseconds: (timing.begin * 1000).round()));
    activeVerse = verse;
    unawaited(service.resume());
  }

  @action
  Future<void> toggle() =>
      playing ? service.pause() : service.playFrom(position);

  @action
  Future<void> seekBy(int seconds) =>
      seekTo(position + Duration(seconds: seconds));

  @action
  Future<void> cycleSpeed() async {
    speed = speed == 1
        ? 1.25
        : speed == 1.25
        ? 1.5
        : 1;
    await service.setSpeed(speed);
  }

  void dispose() {
    setWakeLock(false);
    setMediaSession(state: 'none');
    _ticker?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    service.dispose();
  }
}
