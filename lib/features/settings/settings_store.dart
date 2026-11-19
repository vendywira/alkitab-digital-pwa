import 'package:mobx/mobx.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'settings_store.g.dart';

class SettingsStore = _SettingsStore with _$SettingsStore;

abstract class _SettingsStore with Store {
  _SettingsStore(this.prefs);

  final SharedPreferences prefs;

  static const scales = [1.0, 1.25, 1.5];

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
    textScale = prefs.getDouble('text_scale') ?? 1.0;
    translation = prefs.getString('translation') ?? 'TB';
    autoDownload = prefs.getBool('auto_download') ?? true;
  }

  @action
  Future<void> setDarkMode(bool value) async {
    darkMode = value;
    await prefs.setBool('dark_mode', value);
  }

  @action
  Future<void> setTextScale(double value) async {
    textScale = value;
    await prefs.setDouble('text_scale', value);
  }

  @action
  Future<void> cycleZoom() async {
    final i = scales.indexOf(textScale);
    await setTextScale(scales[(i + 1) % scales.length]);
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
