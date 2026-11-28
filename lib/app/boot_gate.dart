import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/bootstrap.dart';
import '../core/services/storage_service.dart';
import '../features/onboarding/onboarding_screen.dart';
import 'loading_view.dart';
import 'scope.dart';

/// Menahan aplikasi sampai paket konten terbuka. Tanpa tombol lewati: tanpa
/// paket, aplikasi tidak punya ayat untuk ditampilkan.
///
/// Instalasi pertama menampilkan halaman onboarding sekaligus progres unduhan
/// Alkitab dari server; pengguna baru masuk setelah paket siap.
class BootGate extends StatefulWidget {
  const BootGate({
    super.key,
    required this.prefs,
    required this.storage,
    required this.onDeps,
  });

  final SharedPreferences prefs;
  final StorageService storage;
  final void Function(AppDeps deps) onDeps;

  @override
  State<BootGate> createState() => _BootGateState();
}

class _BootGateState extends State<BootGate> {
  double _progress = 0;
  String _message = 'Sedang memuat Alkitab…';
  String? _error;
  late final bool _firstRun =
      !(widget.prefs.getBool('onboarding_done') ?? false);

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _error = null;
      _progress = 0;
      _message = 'Sedang memuat Alkitab…';
    });
    try {
      final deps = await bootstrap(
        widget.prefs,
        widget.storage,
        onProgress: (progress, message) {
          if (!mounted) return;
          setState(() {
            _progress = progress;
            _message = message;
          });
        },
      );
      if (!mounted) return;
      widget.onDeps(deps);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ContentInstallException
            ? e.message
            : 'Gagal menyiapkan Alkitab. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: _firstRun
          ? OnboardingScreen(
              loading: true,
              progress: _progress,
              message: _message,
              error: _error,
              onRetry: _run,
            )
          : BootLoadingView(
              progress: _progress,
              message: _message,
              error: _error,
              onRetry: _run,
            ),
    );
  }
}
