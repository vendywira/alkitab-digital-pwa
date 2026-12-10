import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'storage_service.dart';

/// Mobile/desktop: file di direktori dokumen aplikasi.
class DbStorageService implements StorageService {
  Future<Directory> _dir() async {
    final dir = await getApplicationDocumentsDirectory();
    final media = Directory(p.join(dir.path, 'media'));
    if (!await media.exists()) await media.create(recursive: true);
    return media;
  }

  Future<File> _file(String key) async =>
      File(p.join((await _dir()).path, key));

  @override
  Future<void> saveFile(String key, Uint8List bytes) async {
    await (await _file(key)).writeAsBytes(bytes, flush: true);
  }

  @override
  Future<Uint8List?> readFile(String key) async {
    final f = await _file(key);
    if (!await f.exists()) return null;
    return f.readAsBytes();
  }

  @override
  Future<bool> exists(String key) async => (await _file(key)).exists();

  @override
  Future<void> deleteFile(String key) async {
    final f = await _file(key);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<String> getMediaUrl(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async {
    final f = await _file(key);
    return f.uri.toString();
  }

  @override
  Future<void> rename(String oldKey, String newKey) async {
    final f = await _file(oldKey);
    if (await f.exists()) await f.rename((await _file(newKey)).path);
  }
}
