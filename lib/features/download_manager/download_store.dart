import 'package:mobx/mobx.dart';

import '../../core/network/api_client.dart';
import '../../core/services/download_service.dart';

part 'download_store.g.dart';

class DownloadStore = _DownloadStore with _$DownloadStore;

abstract class _DownloadStore with Store {
  _DownloadStore(this.api, this.service);

  final ApiClient api;
  final DownloadService service;

  @observable
  bool isLoading = false;

  @observable
  double progress = 0;

  @observable
  String? error;

  @observable
  Manifest? manifest;

  @observable
  bool done = false;

  @action
  Future<void> loadManifest() async {
    isLoading = true;
    error = null;
    try {
      manifest = await api.manifest();
    } catch (e) {
      error = 'Manifest tidak bisa dimuat. Periksa koneksi.';
    } finally {
      isLoading = false;
    }
  }

  @action
  Future<bool> download() async {
    final m = manifest;
    if (m == null) {
      error = 'Manifest belum tersedia.';
      return false;
    }
    isLoading = true;
    error = null;
    progress = 0;
    try {
      final ok = await service.downloadContent(
        m,
        onProgress: (p) => progress = p,
      );
      if (!ok) error = 'Unduhan gagal atau checksum tidak cocok. Coba lagi.';
      done = ok;
      return ok;
    } catch (e) {
      error = 'Paket tidak bisa diproses: ${e.runtimeType}';
      return false;
    } finally {
      isLoading = false;
    }
  }
}
