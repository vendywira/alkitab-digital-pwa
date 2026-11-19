import 'package:mobx/mobx.dart';

import '../../core/services/sync_service.dart';

part 'sync_store.g.dart';

class SyncStore = _SyncStore with _$SyncStore;

abstract class _SyncStore with Store {
  _SyncStore(this.service);

  final SyncService service;

  @observable
  bool isSyncing = false;

  @observable
  double progress = 0;

  @observable
  String? message;

  @observable
  SyncOutcome? outcome;

  @action
  Future<void> check() async {
    isSyncing = true;
    message = null;
    outcome = await service.checkAndApply(onProgress: (p) => progress = p);
    message = switch (outcome!) {
      SyncOutcome.upToDate => 'Konten sudah terbaru.',
      SyncOutcome.serverOlder => 'Versi server lebih lama, diabaikan.',
      SyncOutcome.downloaded =>
        'Paket baru terverifikasi. Penerapan otomatis belum aktif di build ini.',
      SyncOutcome.failed => 'Sinkron gagal. Data lama tetap dipakai.',
    };
    isSyncing = false;
  }
}
