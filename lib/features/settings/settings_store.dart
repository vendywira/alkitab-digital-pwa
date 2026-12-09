import 'package:mobx/mobx.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'settings_store.g.dart';

class SettingsStore = _SettingsStore with _$SettingsStore;

abstract class _SettingsStore with Store {
  _SettingsStore(this.prefs);

  final SharedPreferences prefs;

  static const scales = [1.0, 1.25, 1.5];

  /// Batas zoom teks lewat cubit; 100% adalah default, 80% dan 200% batasnya.
  static const minTextScale = 0.8;
  static const maxTextScale = 2.0;

  @observable
  bool darkMode = false;

  @observable
  double textScale = 1.0;

  @observable
  String translation = 'TB';

  @observable
  bool autoDownload = true;

  /// Posisi baca terakhir: kitab, pasal, ayat teratas di layar (0 = belum ada).
  @observable
  int lastReadBookId = 0;
  @observable
  int lastReadChapter = 0;
  @observable
  int lastReadVerse = 0;

  @computed
  int get zoomPercent => (textScale * 100).round();

  @action
  void load() {
    darkMode = prefs.getBool('dark_mode') ?? false;
    previewTextScale(prefs.getDouble('text_scale') ?? 1.0);
    translation = prefs.getString('translation') ?? 'TB';
    autoDownload = prefs.getBool('auto_download') ?? true;
    lastReadBookId = prefs.getInt('last_read_book') ?? 0;
    lastReadChapter = prefs.getInt('last_read_chapter') ?? 0;
    lastReadVerse = prefs.getInt('last_read_verse') ?? 0;
  }

  @action
  Future<void> setDarkMode(bool value) async {
    darkMode = value;
    await prefs.setBool('dark_mode', value);
  }

  /// Ubah ukuran teks tanpa menulis ke penyimpanan (dipakai saat cubit).
  @action
  void previewTextScale(double value) {
    final clamped = value.clamp(minTextScale, maxTextScale);
    textScale = (clamped * 100).round() / 100;
  }

  /// Simpan ukuran teks yang sedang dipakai.
  @action
  Future<void> commitTextScale() async {
    await prefs.setDouble('text_scale', textScale);
  }

  @action
  Future<void> setTextScale(double value) async {
    previewTextScale(value);
    await commitTextScale();
  }

  @action
  Future<void> cycleZoom() async {
    final next = scales.firstWhere(
      (s) => s > textScale + 0.001,
      orElse: () => scales.first,
    );
    await setTextScale(next);
  }

  @action
  Future<void> setTranslation(String value) async {
    translation = value;
    await prefs.setString('translation', value);
  }

  @action
  Future<void> setAutoDownload(bool value) async {
    autoDownload = value;
    await prefs.setBool('auto_download', value);
  }

  /// Simpan posisi baca terakhir supaya dibuka lagi saat aplikasi dimuat ulang.
  @action
  Future<void> saveReadingPosition(int bookId, int chapter, int verse) async {
    final v = verse > 0 ? verse : 0;
    if (bookId <= 0 || chapter <= 0) return;
    // Lewati tulis kalau tidak berubah: guliran bolak-balik tidak perlu
    // menyentuh penyimpanan.
    if (bookId == lastReadBookId &&
        chapter == lastReadChapter &&
        v == lastReadVerse) {
      return;
    }
    lastReadBookId = bookId;
    lastReadChapter = chapter;
    lastReadVerse = v;
    await prefs.setInt('last_read_book', lastReadBookId);
    await prefs.setInt('last_read_chapter', lastReadChapter);
    await prefs.setInt('last_read_verse', lastReadVerse);
  }
}
