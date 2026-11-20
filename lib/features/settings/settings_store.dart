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

  @computed
  int get zoomPercent => (textScale * 100).round();

  @action
  void load() {
    darkMode = prefs.getBool('dark_mode') ?? false;
    previewTextScale(prefs.getDouble('text_scale') ?? 1.0);
    translation = prefs.getString('translation') ?? 'TB';
    autoDownload = prefs.getBool('auto_download') ?? true;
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
}
