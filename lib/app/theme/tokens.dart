import 'package:flutter/material.dart';

/// Design token dari FigCraft `alkitab-pwa-mockup`. Jangan hardcode di layar.
abstract final class AppTokens {
  static const primary = Color(0xFF1A237E);
  static const primarySoft = Color(0xFFE7E9F7);
  static const accent = Color(0xFFFFB300);
  static const bg = Color(0xFFF5F5F5);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF212121);
  static const textMuted = Color(0xFF757575);
  static const textFaint = Color(0xFF9E9E9E);
  static const border = Color(0xFFE0E0E0);
  static const highlight = Color(0xFFFFF3C4);
  static const darkBg = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E1E);
  static const darkBar = Color(0xFF0D1030);

  static const fontFamily = 'Inter';

  /// Font teks ayat. Mockup memakai Inter; ganti ke 'Lora' bila spec serif menang.
  static const verseFontFamily = fontFamily;

  static const radiusSm = 8.0;
  static const radiusMd = 12.0;
  static const radiusLg = 24.0;

  static const space4 = 4.0;
  static const space6 = 6.0;
  static const space8 = 8.0;
  static const space12 = 12.0;
  static const space16 = 16.0;
  static const space24 = 24.0;

  static const navHeight = 80.0;
  static const appBarHeight = 56.0;

  static const fsTitle = 28.0;
  static const fsSheetTitle = 18.0;
  static const fsPericope = 17.0;
  static const fsVerse = 15.0;
  static const fsBody = 13.0;
  static const fsMeta = 11.0;
}

abstract final class AppTheme {
  static ThemeData light() => _build(
        brightness: Brightness.light,
        background: AppTokens.bg,
        surface: AppTokens.surface,
        onSurface: AppTokens.text,
        bar: AppTokens.primary,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        background: AppTokens.darkBg,
        surface: AppTokens.darkSurface,
        onSurface: const Color(0xFFEDEDED),
        bar: AppTokens.darkBar,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color onSurface,
    required Color bar,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppTokens.primary,
      brightness: brightness,
    ).copyWith(
      primary: AppTokens.primary,
      secondary: AppTokens.accent,
      surface: surface,
      onSurface: onSurface,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTokens.fontFamily,
      scaffoldBackgroundColor: background,
      colorScheme: scheme,
      dividerColor: AppTokens.border,
      appBarTheme: AppBarTheme(
        backgroundColor: bar,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppTokens.appBarHeight,
        titleTextStyle: const TextStyle(
          fontFamily: AppTokens.fontFamily,
          fontSize: AppTokens.fsSheetTitle,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      textTheme: Typography.material2021()
          .black
          .apply(
            bodyColor: onSurface,
            displayColor: onSurface,
            fontFamily: AppTokens.fontFamily,
          )
          .copyWith(
            bodyMedium: TextStyle(
              fontFamily: AppTokens.fontFamily,
              fontSize: AppTokens.fsBody,
              color: onSurface,
            ),
          ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF323232),
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}

/// Gaya teks yang nilainya diambil langsung dari mockup.
abstract final class AppText {
  static const verse = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fsVerse,
    height: 1.5,
  );

  static const pericope = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fsPericope,
    fontWeight: FontWeight.bold,
    color: AppTokens.primary,
  );

  static const sheetTitle = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fsSheetTitle,
    fontWeight: FontWeight.bold,
    color: AppTokens.primary,
  );

  static const body = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fsBody,
  );

  static const meta = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fsMeta,
    color: AppTokens.textMuted,
  );

  /// Warna teks sekunder yang tetap terbaca di tema gelap.
  static Color muted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFBDBDBD)
          : AppTokens.textMuted;
}
