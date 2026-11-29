import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'captured_media.dart';

/// Foto/video memakai kamera bawaan perangkat lewat
/// `<input type="file" capture>`, sehingga ada preview dan kontrol native.
Future<CapturedMedia?> takePhoto() => _captureWithCamera(MediaKind.photo);

Future<CapturedMedia?> recordVideo() => _captureWithCamera(MediaKind.video);

Future<CapturedMedia?> _captureWithCamera(MediaKind kind) async {
  final video = kind == MediaKind.video;
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = video ? 'video/*' : 'image/*'
    ..setAttribute('capture', video ? 'camcorder' : 'environment');
  input.style
    ..position = 'fixed'
    ..opacity = '0'
    ..pointerEvents = 'none';

  final done = Completer<void>();
  void finish() {
    if (!done.isCompleted) done.complete();
  }

  final listener = ((web.Event _) => finish()).toJS;
  input.addEventListener('change', listener);
  input.addEventListener('cancel', listener);
  web.document.body?.append(input);
  try {
    // Harus dipanggil dari gesture pengguna agar browser membuka kamera.
    input.click();
    await done.future.timeout(const Duration(minutes: 10), onTimeout: () {});
    final file = input.files?.item(0);
    if (file == null || file.name.isEmpty) return null;
    final buffer = await file.arrayBuffer().toDart;
    final bytes = buffer.toDart.asUint8List();
    if (bytes.isEmpty) return null;
    final mime = file.type.isNotEmpty
        ? file.type
        : (video ? 'video/mp4' : 'image/jpeg');
    return CapturedMedia(bytes: bytes, name: file.name, mime: mime);
  } catch (_) {
    return null;
  } finally {
    input.remove();
  }
}

Future<CaptureSession?> startVoiceRecording() => _startMp3Recording();

@JS('Mp3VoiceRecorder.start')
external JSPromise<JSObject> _mp3Start(web.MediaStream stream);

extension type _Mp3Recording._(JSObject _) implements JSObject {
  external JSPromise<JSObject> stop();
  external JSPromise<JSAny?> cancel();
}

extension type _Mp3Result._(JSObject _) implements JSObject {
  external JSArrayBuffer get buffer;
  external int get durationMs;
}

Future<CaptureSession?> _startMp3Recording() async {
  if (!web.window.isSecureContext) {
    throw const CaptureException(
      'Perekaman hanya berjalan di HTTPS atau localhost. Buka aplikasi lewat '
      'alamat https:// atau http://localhost.',
    );
  }
  final stream = await _openStream(video: false, audio: true);
  if (stream.getAudioTracks().toDart.isEmpty) {
    _stopStream(stream);
    throw const CaptureException('Mikrofon tidak terdeteksi.');
  }
  final startedAt = DateTime.now();
  try {
    final rec = await _mp3Start(
      stream,
    ).toDart.timeout(const Duration(seconds: 15));
    return _Mp3Session(_Mp3Recording._(rec), stream, startedAt);
  } on TimeoutException {
    _stopStream(stream);
    throw const CaptureException(
      'Perekam suara gagal dimulai. Tutup aplikasi lain yang memakai mikrofon '
      'lalu coba lagi.',
    );
  } catch (e) {
    _stopStream(stream);
    throw CaptureException(_voiceStartMessage(e));
  }
}

class _Mp3Session implements CaptureSession {
  _Mp3Session(this._rec, this._stream, this.startedAt);

  final _Mp3Recording _rec;
  final web.MediaStream _stream;
  @override
  final DateTime startedAt;
  bool _done = false;

  @override
  Future<CapturedMedia?> stop() async {
    if (_done) return null;
    _done = true;
    try {
      final raw = await _rec.stop().toDart.timeout(const Duration(seconds: 30));
      final result = _Mp3Result._(raw);
      final bytes = result.buffer.toDart.asUint8List();
      if (bytes.isEmpty) return null;
      return CapturedMedia(
        bytes: bytes,
        name: 'voice-${startedAt.millisecondsSinceEpoch}.mp3',
        mime: 'audio/mpeg',
        durationMs: result.durationMs,
      );
    } on TimeoutException {
      throw const CaptureException(
        'Penyimpanan rekaman terlalu lama. Coba rekam lebih pendek.',
      );
    } finally {
      _stopStream(_stream);
    }
  }

  @override
  void cancel() {
    if (_done) return;
    _done = true;
    unawaited(_rec.cancel().toDart.catchError((Object _) => null));
    _stopStream(_stream);
  }
}

String _voiceStartMessage(Object error) {
  final text = error.toString();
  if (text.contains('NotAllowedError') || text.contains('Permission')) {
    return 'Izin mikrofon ditolak. Ketuk ikon kunci di address bar, izinkan '
        'mikrofon, lalu coba lagi.';
  }
  if (text.contains('NotFoundError') || text.contains('DevicesNotFound')) {
    return 'Mikrofon tidak ditemukan di perangkat ini.';
  }
  if (text.contains('NotReadableError') || text.contains('TrackStartError')) {
    return 'Mikrofon sedang dipakai aplikasi lain. Tutup aplikasi itu lalu '
        'coba lagi.';
  }
  // Pesan dari modul JS sudah berbahasa Indonesia.
  if (text.contains('mendukung')) {
    return text.replaceFirst(RegExp(r'^Error:\s*'), '');
  }
  return 'Tidak bisa memulai perekaman suara: $text';
}

Future<CaptureSession?> startVideoRecording() => _startRecording();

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
    // Hitung durasi sebelum menunggu `stop()` browser: proses stop bisa makan
    // waktu dan membuat durasi rekaman tampak lebih panjang.
    final elapsed = DateTime.now().difference(startedAt);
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
      durationMs: elapsed.inMilliseconds,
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

Future<CaptureSession?> _startRecording() async {
  if (!web.window.isSecureContext) {
    throw const CaptureException(
      'Perekaman hanya berjalan di HTTPS atau localhost. Buka aplikasi lewat '
      'alamat https:// atau http://localhost.',
    );
  }
  const candidates = [
    'video/webm;codecs=vp9,opus',
    'video/webm;codecs=vp8,opus',
    'video/webm',
    'video/mp4',
  ];
  final mime = candidates.firstWhere(
    (type) => web.MediaRecorder.isTypeSupported(type),
    orElse: () => '',
  );
  if (mime.isEmpty) {
    throw const CaptureException(
      'Browser ini tidak mendukung perekaman video. Coba Chrome, Edge, atau '
      'Safari terbaru.',
    );
  }

  final stream = await _openStream(video: true, audio: true);
  if (stream.getAudioTracks().toDart.isEmpty) {
    _stopStream(stream);
    throw const CaptureException('Mikrofon tidak terdeteksi.');
  }
  if (stream.getVideoTracks().toDart.isEmpty) {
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
      kind: MediaKind.video,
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
    pending.then((stream) {
      if (timedOut) _stopStream(stream);
    }, onError: (Object _) {}),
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
