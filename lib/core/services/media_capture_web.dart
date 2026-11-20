import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'captured_media.dart';

const _photoName = 'foto.png';

/// Ambil foto dari kamera perangkat lewat `getUserMedia` + canvas.
Future<CapturedMedia?> takePhoto() async {
  web.MediaStream? stream;
  web.HTMLVideoElement? video;
  try {
    stream = await _openStream(video: true, audio: false);
    final element = web.HTMLVideoElement()
      ..srcObject = stream
      ..autoplay = true
      ..muted = true;
    element.style
      ..position = 'fixed'
      ..opacity = '0'
      ..pointerEvents = 'none';
    video = element;
    web.document.body?.append(element);

    final metadata = Completer<void>();
    element.onloadedmetadata = ((web.Event _) {
      if (!metadata.isCompleted) metadata.complete();
    }).toJS;
    await element.play().toDart;
    await metadata.future.timeout(const Duration(seconds: 5), onTimeout: () {});
    // Beri waktu satu frame kamera terlihat sebelum ditangkap.
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final width = element.videoWidth;
    final height = element.videoHeight;
    if (width == 0 || height == 0) return null;

    final canvas = web.HTMLCanvasElement()
      ..width = width
      ..height = height;
    final context = canvas.getContext('2d');
    if (context != null) {
      (context as web.CanvasRenderingContext2D).drawImage(element, 0, 0);
    }
    final bytes = await _canvasPng(canvas);
    if (bytes == null || bytes.isEmpty) return null;
    return CapturedMedia(bytes: bytes, name: _photoName, mime: 'image/png');
  } on CaptureException {
    rethrow;
  } catch (_) {
    return null;
  } finally {
    video?.remove();
    _stopStream(stream);
  }
}

Future<CaptureSession?> startVoiceRecording() =>
    _startRecording(kind: MediaKind.voice);

Future<CaptureSession?> startVideoRecording() =>
    _startRecording(kind: MediaKind.video);

class _RecorderSession implements CaptureSession {
  _RecorderSession({
    required this.stream,
    required this.recorder,
    required this.chunks,
    required this.kind,
    required this.mime,
    required this.startedAt,
  });

  final web.MediaStream stream;
  final web.MediaRecorder recorder;
  final List<web.Blob> chunks;
  final MediaKind kind;
  final String mime;
  bool _finished = false;
  String? _failure;

  @override
  final DateTime startedAt;

  @override
  Future<CapturedMedia?> stop() async {
    if (_finished) return null;
    _finished = true;
    final stopped = Completer<void>();
    recorder.onstop = ((web.Event _) {
      if (!stopped.isCompleted) stopped.complete();
    }).toJS;
    // Di sebagian browser, chunk terakhir hanya keluar saat stop/data diminta.
    try {
      recorder.requestData();
    } catch (_) {}
    try {
      recorder.stop();
    } catch (_) {}
    await stopped.future.timeout(const Duration(seconds: 3), onTimeout: () {});
    _stopStream(stream);

    if (_failure != null) throw CaptureException(_failure!);
    if (chunks.isEmpty) return null;
    final blob = web.Blob(
      <JSAny>[for (final chunk in chunks) chunk].toJS,
      web.BlobPropertyBag(type: mime),
    );
    final buffer = await blob.arrayBuffer().toDart;
    final bytes = buffer.toDart.asUint8List();
    if (bytes.isEmpty) return null;

    return CapturedMedia(
      bytes: bytes,
      name: '${kind.name}-${startedAt.millisecondsSinceEpoch}$_extension',
      mime: mime,
      durationMs: DateTime.now().difference(startedAt).inMilliseconds,
    );
  }

  @override
  void cancel() {
    if (_finished) return;
    _finished = true;
    try {
      recorder.stop();
    } catch (_) {}
    _stopStream(stream);
  }

  String get _extension {
    if (mime.contains('mp4')) return '.mp4';
    if (mime.contains('ogg')) return '.ogg';
    return '.webm';
  }

  void markFailed(String message) => _failure = message;
}

Future<CaptureSession?> _startRecording({required MediaKind kind}) async {
  final video = kind == MediaKind.video;
  if (!web.window.isSecureContext) {
    throw const CaptureException(
      'Perekaman hanya berjalan di HTTPS atau localhost. Buka aplikasi lewat '
      'alamat https:// atau http://localhost.',
    );
  }
  final candidates = video
      ? [
          'video/webm;codecs=vp9,opus',
          'video/webm;codecs=vp8,opus',
          'video/webm',
          'video/mp4',
        ]
      : [
          'audio/webm;codecs=opus',
          'audio/webm',
          'audio/ogg;codecs=opus',
          'audio/mp4',
          'audio/aac',
        ];
  final mime = candidates.firstWhere(
    (type) => web.MediaRecorder.isTypeSupported(type),
    orElse: () => '',
  );
  if (mime.isEmpty) {
    throw CaptureException(
      'Browser ini tidak mendukung perekaman ${video ? 'video' : 'suara'}. '
      'Coba Chrome, Edge, atau Safari terbaru.',
    );
  }

  final stream = await _openStream(video: video, audio: true);
  if (stream.getAudioTracks().toDart.isEmpty) {
    _stopStream(stream);
    throw const CaptureException('Mikrofon tidak terdeteksi.');
  }
  if (video && stream.getVideoTracks().toDart.isEmpty) {
    _stopStream(stream);
    throw const CaptureException('Kamera tidak terdeteksi.');
  }

  try {
    final chunks = <web.Blob>[];
    final recorder = web.MediaRecorder(
      stream,
      web.MediaRecorderOptions(mimeType: mime),
    );
    final session = _RecorderSession(
      stream: stream,
      recorder: recorder,
      chunks: chunks,
      kind: kind,
      mime: mime,
      startedAt: DateTime.now(),
    );
    recorder.ondataavailable = ((web.BlobEvent event) {
      if (event.data.size > 0) chunks.add(event.data);
    }).toJS;
    recorder.onerror = ((web.Event _) {
      session.markFailed(
        'Perekaman berhenti karena masalah perangkat. Coba mulai lagi.',
      );
    }).toJS;
    // Timeslice: chunk dikirim tiap 500 ms supaya rekaman tidak hilang.
    recorder.start(500);
    return session;
  } catch (_) {
    _stopStream(stream);
    throw const CaptureException(
      'Tidak bisa memulai perekaman. Tutup aplikasi lain yang memakai '
      'mikrofon/kamera lalu coba lagi.',
    );
  }
}

/// Jeda maksimum menunggu prompt izin browser dijawab.
///
/// Tanpa batas ini, `getUserMedia` yang tidak pernah selesai (prompt belum
/// dijawab, izin OS diblokir) membuat dialog rekam macet di "Menunggu izin".
const _permissionTimeout = Duration(seconds: 30);

Future<web.MediaStream> _openStream({
  required bool video,
  required bool audio,
}) async {
  final JSPromise<web.MediaStream> request;
  try {
    request = web.window.navigator.mediaDevices.getUserMedia(
      web.MediaStreamConstraints(video: video.toJS, audio: audio.toJS),
    );
  } catch (e) {
    throw CaptureException(_messageFor(e));
  }
  var timedOut = false;
  final pending = request.toDart;
  // Izin yang baru diberikan setelah timeout tidak boleh meninggalkan
  // mikrofon/kamera tetap aktif.
  unawaited(
    pending.then(
      (stream) {
        if (timedOut) _stopStream(stream);
      },
      onError: (Object _) {},
    ),
  );
  try {
    return await pending.timeout(_permissionTimeout);
  } on TimeoutException {
    timedOut = true;
    throw CaptureException(await _permissionHint(video: video));
  } catch (e) {
    throw CaptureException(_messageFor(e));
  }
}

/// Pesan sesuai status izin browser saat prompt tidak kunjung dijawab.
Future<String> _permissionHint({required bool video}) async {
  final device = video ? 'kamera & mikrofon' : 'mikrofon';
  try {
    final status = await web.window.navigator.permissions
        .query(
          JSObject()
            ..setProperty('name'.toJS, (video ? 'camera' : 'microphone').toJS),
        )
        .toDart
        .timeout(const Duration(seconds: 2));
    return switch (status.state) {
      'granted' =>
        'Izin $device sudah aktif, tetapi browser belum memulai perekaman. '
            'Pastikan $device tidak dipakai aplikasi lain dan diizinkan di '
            'pengaturan sistem, lalu tekan Coba lagi.',
      'denied' =>
        'Izin $device diblokir browser. Buka ikon kunci di address bar, '
            'izinkan $device, lalu tekan Coba lagi.',
      _ =>
        'Prompt izin $device belum dijawab. Ketuk ikon izin di address bar '
            'dan pilih Izinkan, lalu tekan Coba lagi.',
    };
  } catch (_) {
    return 'Prompt izin $device tidak muncul. Buka ikon kunci di address bar, '
        'izinkan $device, lalu tekan Coba lagi.';
  }
}

String _messageFor(Object error) {
  final text = error.toString();
  if (text.contains('NotAllowedError') || text.contains('Permission')) {
    return 'Izin mikrofon/kamera ditolak. Ketuk ikon kunci di address bar, '
        'izinkan mikrofon/kamera, lalu coba lagi.';
  }
  if (text.contains('NotFoundError') || text.contains('DevicesNotFound')) {
    return 'Mikrofon/kamera tidak ditemukan di perangkat ini.';
  }
  if (text.contains('NotReadableError') || text.contains('TrackStartError')) {
    return 'Mikrofon/kamera sedang dipakai aplikasi lain. Tutup aplikasi itu '
        'lalu coba lagi.';
  }
  if (text.contains('NotSupportedError') || text.contains('SecurityError')) {
    return 'Perekaman hanya berjalan di HTTPS atau localhost.';
  }
  return 'Tidak bisa mengakses mikrofon/kamera: $error';
}

void _stopStream(web.MediaStream? stream) {
  if (stream == null) return;
  for (final track in stream.getTracks().toDart) {
    track.stop();
  }
}

Future<Uint8List?> _canvasPng(web.HTMLCanvasElement canvas) {
  final completer = Completer<Uint8List?>();
  canvas.toBlob(
    ((web.Blob? blob) {
      if (blob == null) {
        completer.complete(null);
        return;
      }
      blob.arrayBuffer().toDart.then(
        (buffer) => completer.complete(buffer.toDart.asUint8List()),
        onError: (_) => completer.complete(null),
      );
    }).toJS,
    'image/png',
  );
  return completer.future;
}
