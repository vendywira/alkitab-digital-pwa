import 'package:alkitab_pwa/core/network/api_client.dart';
import 'package:alkitab_pwa/features/reader/commentary_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi extends ApiClient {
  _FakeApi(this.error);

  final Object? error;

  @override
  Future<Commentary> commentary({
    required int bookId,
    required int chapter,
    required int verse,
  }) async {
    if (error != null) throw error!;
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

void main() {
  testWidgets('menampilkan tafsiran dari API', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CommentaryScreen(
          reference: 'Yohanes 3:16',
          bookId: 43,
          chapter: 3,
          verse: 16,
          api: _FakeApi(null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yohanes 3:16'), findsOneWidget);
    expect(find.textContaining('Kasih Allah besar'), findsOneWidget);
  });

  testWidgets('menampilkan pesan gagal dan tombol coba lagi', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CommentaryScreen(
          reference: 'Yohanes 3:16',
          bookId: 43,
          chapter: 3,
          verse: 16,
          api: _FakeApi(StateError('offline')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('tidak bisa dimuat'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });
}
