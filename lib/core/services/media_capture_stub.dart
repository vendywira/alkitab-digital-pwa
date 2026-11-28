import 'captured_media.dart';

/// Kamera langsung belum tersedia di luar web; pemilih file tetap bisa dipakai.
Future<CapturedMedia?> takePhoto() async => null;

Future<CapturedMedia?> recordVideo() async => null;

Future<CaptureSession?> startVoiceRecording() async => null;

Future<CaptureSession?> startVideoRecording() async => null;
