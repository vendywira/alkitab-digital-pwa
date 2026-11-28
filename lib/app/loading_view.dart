import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'loading_verses.dart';
import 'theme/tokens.dart';

/// Kutipan ayat yang berganti otomatis. Dipakai splash Flutter dan onboarding.
class RotatingVerse extends StatefulWidget {
  const RotatingVerse({
    super.key,
    this.fontSize = 16,
    this.textColor = Colors.white,
    this.referenceColor = AppTokens.accent,
    this.textAlign = TextAlign.center,
    this.compact = false,
  });

  final double fontSize;
  final Color textColor;
  final Color referenceColor;
  final TextAlign textAlign;
  final bool compact;

  @override
  State<RotatingVerse> createState() => _RotatingVerseState();
}

class _RotatingVerseState extends State<RotatingVerse> {
  late int _index = Random().nextInt(loadingVerses.length);
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 7),
    (_) => setState(() => _index = (_index + 1) % loadingVerses.length),
  );

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final verse = loadingVerses[_index];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: Column(
        key: ValueKey(_index),
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '“${verse.text}”',
            textAlign: widget.textAlign,
            style: TextStyle(
              fontFamily: AppTokens.verseFontFamily,
              fontSize: widget.fontSize,
              height: 1.55,
              fontStyle: FontStyle.italic,
              color: widget.textColor,
            ),
          ),
          SizedBox(height: widget.compact ? AppTokens.space6 : AppTokens.space10),
          Text(
            verse.reference.toUpperCase(),
            style: TextStyle(
              fontFamily: AppTokens.fontFamily,
              fontSize: widget.compact ? AppTokens.fs10 : AppTokens.fs11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: widget.referenceColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Layar tunggu brand: logo, ayat berganti, progres asli dari `bootstrap()`.
class BootLoadingView extends StatelessWidget {
  const BootLoadingView({
    super.key,
    required this.progress,
    required this.message,
    this.error,
    this.onRetry,
  });

  final double progress;
  final String message;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final loading = progress > 0 && progress < 1;
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.4, -0.8),
            radius: 1.4,
            colors: [Color(0xFF1E60C8), AppTokens.primary, Color(0xFF051E48)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppTokens.space24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                      child: Image.asset(
                        'assets/branding/app_icon.png',
                        width: 88,
                        height: 88,
                      ),
                    ),
                    const SizedBox(height: AppTokens.space16),
                    const Text(
                      'Alkitab Digital',
                      style: TextStyle(
                        fontFamily: AppTokens.fontFamily,
                        fontSize: AppTokens.fs20,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: AppTokens.space32),
                    const RotatingVerse(fontSize: 15),
                    const SizedBox(height: AppTokens.space32),
                    if (error == null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: loading ? progress : null,
                          minHeight: 5,
                          backgroundColor: Colors.white24,
                          color: AppTokens.accent,
                        ),
                      ),
                      const SizedBox(height: AppTokens.space12),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: AppTokens.fontFamily,
                          fontSize: AppTokens.fs12,
                          color: Colors.white70,
                        ),
                      ),
                    ] else ...[
                      Text(
                        error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: AppTokens.fontFamily,
                          fontSize: AppTokens.fs13,
                          color: Color(0xFFFFE0E0),
                        ),
                      ),
                      const SizedBox(height: AppTokens.space16),
                      FilledButton(
                        onPressed: onRetry,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTokens.accent,
                          foregroundColor: AppTokens.text,
                        ),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
