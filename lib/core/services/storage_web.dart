import 'dart:js_interop';
import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';
import 'package:web/web.dart' as web;

import 'storage_service.dart';
import 'webm_duration.dart';

/// Web: IndexedDB lewat idb_shim. Media dikembalikan sebagai Blob URL.
class DbStorageService implements StorageService {
  static const _store = 'files';
  static const _dbName = 'alkitab_media';

  Future<Database>? _dbFuture;

  Future<Database> _open() => _dbFuture ??= idbFactoryBrowser.open(
    _dbName,
    version: 1,
    onUpgradeNeeded: (e) {
      e.database.createObjectStore(_store);
    },
  );

  Future<void> _write(String key, Object value) async {
    final db = await _open();
    final txn = db.transaction(_store, idbModeReadWrite);
    await txn.objectStore(_store).put(value, key);
    await txn.completed;
  }

  @override
  Future<void> saveFile(String key, Uint8List bytes) => _write(key, bytes);

  @override
  Future<Uint8List?> readFile(String key) async {
    final db = await _open();
    final txn = db.transaction(_store, idbModeReadOnly);
    final value = await txn.objectStore(_store).getObject(key);
    return value is Uint8List ? value : null;
  }

  @override
  Future<bool> exists(String key) async {
    final db = await _open();
    final txn = db.transaction(_store, idbModeReadOnly);
    return await txn.objectStore(_store).count(key) > 0;
  }

  @override
  Future<void> deleteFile(String key) async {
    final db = await _open();
    final txn = db.transaction(_store, idbModeReadWrite);
    await txn.objectStore(_store).delete(key);
    await txn.completed;
  }

  @override
  Future<String> getMediaUrl(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async {
    var bytes = await readFile(key);
    if (bytes == null) return '';
    // Rekaman MediaRecorder tak menyimpan durasi; tambal di salinan sementara
    // agar just_audio bisa seek & menggerakkan timeline (file asli utuh).
    if (duration != null && mime.contains('webm')) {
      bytes = patchWebmDuration(bytes, duration);
    }
    final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
    return web.URL.createObjectURL(blob);
  }

  @override
  Future<void> rename(String oldKey, String newKey) async {
    final bytes = await readFile(oldKey);
    if (bytes == null) return;
    await saveFile(newKey, bytes);
    await deleteFile(oldKey);
  }
}
