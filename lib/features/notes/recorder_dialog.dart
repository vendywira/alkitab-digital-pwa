import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../core/services/captured_media.dart';
import '../../core/services/media_capture.dart';

/// Fungsi mulai rekaman; bisa diganti di test tanpa plugin browser.
typedef CaptureStarter = Future<CaptureSession?> Function();

/// Dialog rekam suara/video: durasi berjalan, status izin, tombol Selesai/Batal.
class RecorderDialog extends StatefulWidget {
  const RecorderDialog({super.key, required this.video, this.start});

  final bool video;
  final CaptureStarter? start;

  @override
  State<RecorderDialog> createState() => _RecorderDialogState();
}

class _RecorderDialogState extends State<RecorderDialog> {
  final Stopwatch _watch = Stopwatch();
  CaptureSession? _session;
  Timer? _ticker;
  String? _error;
  bool _saving = false;
  bool _starting = true;

  @override
  void initState() {
    super.initState();
    // Jam mulai berdetak sejak dialog dibuka supaya pengguna melihat progres
    // walau izin mikrofon/kamera masih ditunggu.
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted) setState(() {});
    });
    _begin();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _session?.cancel();
    super.dispose();
  }

  Future<void> _begin() async {
    _session?.cancel();
    _session = null;
    _watch
      ..reset()
      ..start();
    setState(() {
      _error = null;
      _starting = true;
    });
    final starter =
        widget.start ??
        (widget.video ? startVideoRecording : startVoiceRecording);
    try {
      final started = await starter();
      if (!mounted) {
        started?.cancel();
        return;
      }
      if (started == null) {
        setState(() {
          _starting = false;
          _error = widget.video
              ? 'Perekaman video tidak didukung di perangkat ini.'
              : 'Perekaman suara tidak didukung di perangkat ini.';
        });
        return;
      }
      _watch
        ..reset()
        ..start();
      setState(() {
        _session = started;
        _starting = false;
      });
    } on CaptureException catch (e) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = 'Tidak bisa memulai rekaman: $e';
      });
    }
  }

  Future<void> _finish() async {
    final active = _session;
    if (active == null || _saving) return;
    _watch.stop();
    setState(() => _saving = true);
    try {
      final media = await active.stop();
      if (!mounted) return;
      if (media == null || media.bytes.isEmpty) {
        setState(() {
          _saving = false;
          _session = null;
          _error =
              'Rekaman kosong. Coba rekam lagi dan pastikan mikrofon/kamera '
              'aktif.';
        });
        return;
      }
      _session = null;
      Navigator.of(context).pop(media);
    } on CaptureException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _session = null;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _session = null;
        _error = 'Rekaman gagal disimpan. Coba rekam lagi.';
      });
    }
  }

  void _cancel() {
    _watch.stop();
    _session?.cancel();
    _session = null;
    Navigator.of(context).pop();
  }

  String get _clock {
    final ms = _watch.elapsed;
    final minutes = ms.inMinutes.toString().padLeft(2, '0');
    final seconds = ms.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final recording = _session != null;
    final status = _error != null
        ? _error!
        : recording
        ? 'Merekam… ketuk Selesai untuk menyimpan.'
        : 'Menunggu izin ${widget.video ? 'kamera & mikrofon' : 'mikrofon'}…';
    return AlertDialog(
      title: Text(widget.video ? 'Rekam video' : 'Rekam suara'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            widget.video ? Icons.videocam_outlined : Icons.mic_none,
            size: 40,
            color: _error == null ? AppTokens.primary : AppTokens.danger,
          ),
          const SizedBox(height: AppTokens.space12),
          Text(
            _clock,
            style: AppText.title28.copyWith(
              color: _error == null ? AppTokens.primary : AppTokens.textFaint,
            ),
          ),
          const SizedBox(height: AppTokens.space8),
          Text(
            status,
            textAlign: TextAlign.center,
            style: AppText.meta11.copyWith(
              color: _error == null ? AppTokens.textSoft : AppTokens.danger,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : _cancel,
          child: Text(recording ? 'Batal' : 'Tutup'),
        ),
        if (_error != null && !_saving && !_starting)
          FilledButton.tonal(
            onPressed: _begin,
            child: const Text('Coba lagi'),
          ),
        if (recording && _error == null)
          FilledButton(
            onPressed: _saving ? null : _finish,
            child: Text(_saving ? 'Menyimpan…' : 'Selesai'),
          ),
      ],
    );
  }
}
