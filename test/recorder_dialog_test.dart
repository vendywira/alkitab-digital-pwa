import 'dart:typed_data';

import 'package:alkitab_pwa/core/services/captured_media.dart';
import 'package:alkitab_pwa/features/notes/recorder_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSession implements CaptureSession {
  _FakeSession({this.media});

  final CapturedMedia? media;
  bool stopped = false;
  bool cancelled = false;

  @override
  final DateTime startedAt = DateTime.now();

  @override
  Future<CapturedMedia?> stop() async {
    stopped = true;
    return media;
  }

  @override
  void cancel() => cancelled = true;
}

void main() {
  testWidgets('jam berjalan dan hasil rekaman disimpan', (tester) async {
    final session = _FakeSession(
      media: CapturedMedia(
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        name: 'voice.webm',
        mime: 'audio/webm',
        durationMs: 1500,
      ),
    );
    CapturedMedia? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<CapturedMedia?>(
              context: context,
              barrierDismissible: false,
              builder: (_) =>
                  RecorderDialog(video: false, start: () async => session),
            ).then((value) => result = value),
            child: const Text('rekam'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('rekam'));
    await tester.pump();
    await tester.pump();

    expect(
      find.text('Merekam… ketuk Selesai untuk menyimpan.'),
      findsOneWidget,
    );
    expect(find.text('00:00'), findsOneWidget);

    // Stopwatch memakai jam nyata, jadi biarkan waktu sungguhan berjalan.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1500)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining(RegExp(r'^00:0[1-9]$')), findsOneWidget);

    await tester.tap(find.text('Selesai'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(session.stopped, isTrue);
    expect(result, isNotNull);
    expect(result!.bytes.length, 4);
    expect(find.byType(RecorderDialog), findsNothing);
  });

  testWidgets('izin ditolak memberi pesan dan bisa coba lagi', (tester) async {
    var attempts = 0;
    final session = _FakeSession();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<CapturedMedia?>(
              context: context,
              barrierDismissible: false,
              builder: (_) => RecorderDialog(
                video: false,
                start: () async {
                  attempts++;
                  if (attempts == 1) {
                    throw const CaptureException(
                      'Izin mikrofon/kamera ditolak.',
                    );
                  }
                  return session;
                },
              ),
            ),
            child: const Text('rekam'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('rekam'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Izin mikrofon/kamera ditolak.'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump();
    expect(attempts, 2);
    expect(
      find.text('Merekam… ketuk Selesai untuk menyimpan.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Batal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.cancelled, isTrue);
  });
}
