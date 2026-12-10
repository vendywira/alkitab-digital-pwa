import 'dart:convert';
import 'dart:typed_data';

import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/core/services/storage_service.dart';
import 'package:alkitab_pwa/features/reader/commentary_screen.dart';
import 'package:alkitab_pwa/features/settings/settings_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const cacheKey = 'commentary_v1_43_3_16.json';

const cached = Commentary(
  reference: 'Yohanes 3:16',
  blocks: [
    CommentaryBlock(type: 'text', text: 'I. Kasih Allah besar.', depth: 0),
  ],
);

class _FakeApi extends ApiClient {
  _FakeApi(this.error);

  final Object? error;

  @override
  Future<Commentary> commentary({
    required int bookId,
    required int chapter,
    required int verse,
    int? endVerse,
  }) async {
    if (error != null) throw error!;
    if (endVerse != null && endVerse > verse) {
      return const Commentary(
        reference: 'Kejadian 1:1–3',
        blocks: [],
        sections: [
          CommentarySection(
            reference: 'Kejadian 1:1–2',
            verse: 1,
            verseEnd: 2,
            blocks: [
              CommentaryBlock(
                type: 'heading',
                text: 'Penciptaan',
                depth: 0,
              ),
              CommentaryBlock(
                type: 'text',
                text: 'Allah menciptakan langit dan bumi.',
                depth: 0,
              ),
            ],
          ),
          CommentarySection(
            reference: 'Kejadian 1:3',
            verse: 3,
            verseEnd: 3,
            blocks: [
              CommentaryBlock(
                type: 'text',
                text: 'Terang dijadikan oleh firman Allah.',
                depth: 0,
              ),
            ],
          ),
        ],
      );
    }
    return const Commentary(
      reference: 'Yohanes 3:16',
      blocks: [
        CommentaryBlock(
          type: 'heading',
          text: 'Percakapan dengan Nikodemus',
          depth: 0,
        ),
        CommentaryBlock(type: 'text', text: 'I. Kasih Allah besar.', depth: 0),
        CommentaryBlock(type: 'text', text: '(1) Anak yang tunggal.', depth: 1),
      ],
    );
  }
}

class _MemStorage implements StorageService {
  final Map<String, Uint8List> files = {};

  @override
  Future<Uint8List?> readFile(String key) async => files[key];

  @override
  Future<bool> exists(String key) async => files.containsKey(key);

  @override
  Future<void> saveFile(String key, Uint8List bytes) async => files[key] = bytes;

  @override
  Future<void> deleteFile(String key) async => files.remove(key);

  @override
  Future<String> getMediaUrl(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) async => '';

  @override
  Future<void> rename(String oldKey, String newKey) async {
    final bytes = files.remove(oldKey);
    if (bytes != null) files[newKey] = bytes;
  }
}

Widget _screen(ApiClient api, StorageService storage, SettingsStore settings) =>
    MaterialApp(
      home: CommentaryScreen(
        reference: 'Yohanes 3:16',
        bookId: 43,
        chapter: 3,
        verse: 16,
        api: api,
        storage: storage,
        settings: settings,
      ),
    );

void main() {
  late SettingsStore settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStore(await SharedPreferences.getInstance());
  });
  testWidgets('menampilkan tafsiran dari API dan menyimpannya', (tester) async {
    final storage = _MemStorage();
    await tester.pumpWidget(_screen(_FakeApi(null), storage, settings));
    await tester.pumpAndSettle();

    expect(find.text('Yohanes 3:16'), findsOneWidget);
    expect(find.textContaining('Kasih Allah besar'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget); // chip Aa di bawah
    expect(storage.files[cacheKey], isNotNull);
  });

  testWidgets('offline tanpa cache menampilkan pesan dan tombol coba lagi', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(_FakeApi(StateError('offline')), _MemStorage(), settings));
    await tester.pumpAndSettle();

    expect(find.textContaining('Tidak ada koneksi'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  testWidgets('geser ke kanan menutup layar tafsiran', (tester) async {
    final storage = _MemStorage();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CommentaryScreen(
                      reference: 'Yohanes 3:16',
                      bookId: 43,
                      chapter: 3,
                      verse: 16,
                      api: _FakeApi(null),
                      storage: storage,
                      settings: settings,
                    ),
                  ),
                ),
                child: const Text('buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    expect(find.byType(CommentaryScreen), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(SingleChildScrollView)),
    );
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(CommentaryScreen), findsNothing);
  });

  testWidgets('tafsiran kosong memberi pesan yang jelas', (tester) async {
    final options = RequestOptions(path: '/api/commentary');
    final error = DioException(
      requestOptions: options,
      response: Response(requestOptions: options, statusCode: 404),
    );
    await tester.pumpWidget(
      _screen(_FakeApi(error), _MemStorage(), settings),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Belum ada tafsiran'), findsOneWidget);
    expect(find.textContaining('Tidak ada koneksi'), findsNothing);
  });

  testWidgets('rentang ditampilkan per perikop tanpa duplikat', (tester) async {
    final storage = _MemStorage();
    await tester.pumpWidget(
      MaterialApp(
        home: CommentaryScreen(
          reference: 'Kejadian 1:1–3',
          bookId: 1,
          chapter: 1,
          verse: 1,
          endVerse: 3,
          api: _FakeApi(null),
          storage: storage,
          settings: settings,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kejadian 1:1–3'), findsOneWidget);
    expect(find.text('Kejadian 1:1–2'), findsOneWidget);
    expect(find.text('Kejadian 1:3'), findsOneWidget);
    expect(find.textContaining('Penciptaan'), findsOneWidget);
    expect(find.textContaining('Terang dijadikan'), findsOneWidget);
    // Hasil gabungan disimpan dengan kunci rentang.
    expect(storage.files['commentary_v1_1_1_1-3.json'], isNotNull);
  });

  testWidgets('offline dengan cache langsung menampilkan tafsiran tersimpan', (
    tester,
  ) async {
    final storage = _MemStorage()
      ..files[cacheKey] = utf8.encode(jsonEncode(cached.toJson()));

    await tester.pumpWidget(_screen(_FakeApi(StateError('offline')), storage, settings));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kasih Allah besar'), findsOneWidget);
    expect(find.textContaining('Tidak ada koneksi'), findsNothing);
  });
}
