import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

/// Server palsu: manifest + ZIP. Field bisa diubah antar panggilan untuk
/// mensimulasikan server yang diperbaiki.
class FakeServer implements HttpClientAdapter {
  FakeServer({
    required this.zip,
    required this.checksum,
    this.version = 2,
    this.schemaVersion = 2,
    this.catalogueOverride,
  });

  Uint8List zip;
  String checksum;
  int version;
  int schemaVersion;
  int manifestCalls = 0;
  List<Map<String, dynamic>>? catalogueOverride;

  Map<String, dynamic> audioTimings = {
    'version': 'tbsuara',
    'book': 1,
    'chapter': 1,
    'audio_url':
        'https://media.sabda.org/alkitab_audio/tb_alkitabsuara/pl/mp3/mobile/01_kejadian/01_kej01.mp3',
    'verses': [
      {'verse': 1, 'begin': 10.0, 'end': 20.0},
      {'verse': 2, 'begin': 20.0, 'end': 35.0},
    ],
  };

  Map<String, dynamic> entry({
    String id = 'tb',
    String name = 'Terjemahan Baru',
    String abbreviation = 'TB',
  }) => {
    'translation': {
      'id': id,
      'name': name,
      'abbreviation': abbreviation,
      'language': 'id',
    },
    'content': {
      'version': version,
      'zip_url': '/api/download/alkitab_${id}_v$version.zip',
      'zip_size': zip.length,
      'zip_checksum': checksum,
      'db_schema_version': schemaVersion,
    },
    'audio': {
      'id': 'tbsuara',
      'name': 'TB Alkitab Suara',
      'base_url': 'https://media.sabda.org/alkitab_audio/tb_alkitabsuara',
      'karaoke_version': 'tbsuara',
      'has_timings': true,
    },
    'audio_packages': <Object>[],
  };

  List<Map<String, dynamic>> get catalogue => catalogueOverride ?? [entry()];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    ResponseBody json(Object payload, [int status = 200]) =>
        ResponseBody.fromString(
          jsonEncode(payload),
          status,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );

    if (options.path.endsWith('/api/translations')) {
      return json({'translations': catalogue});
    }
    if (options.path.endsWith('/api/manifest')) {
      manifestCalls++;
      final id = options.queryParameters['id'];
      if (id == null || id.isEmpty) return json(catalogue.first);
      final match = catalogue.where(
        (item) =>
            (item['translation'] as Map?)?['id']?.toString().toLowerCase() ==
            id.toLowerCase(),
      );
      if (match.isEmpty) {
        return json({'message': 'Terjemahan tidak tersedia.'}, 404);
      }
      return json(match.first);
    }
    if (options.path.endsWith('/api/audio/timings')) {
      return json(audioTimings);
    }
    return ResponseBody.fromBytes(zip, 200);
  }

  @override
  void close({bool force = false}) {}
}

Uint8List buildZip(List<int> dbBytes) {
  final archive = Archive()
    ..addFile(ArchiveFile('alkitab_content.db', dbBytes.length, dbBytes));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String checksumOf(Uint8List bytes) => 'sha256:${sha256.convert(bytes)}';
