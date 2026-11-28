import 'package:flutter/material.dart';

/// Design token dari FigCraft `alkitab-pwa-mockup`. Jangan hardcode di layar.
abstract final class AppTokens {
  // ── Warna ────────────────────────────────────────────────────────────────
  static const primary = Color(0xFF0D47A1);
  static const primarySoft = Color(0xFFE3F2FD);
  static const accent = Color(0xFFFFB300);
  static const bg = Color(0xFFF5F5F5);
  static const surface = Color(0xFFFFFFFF);
  static const track = Color(0xFFE9E9E9);
  static const text = Color(0xFF212121);
  static const textAlt = Color(0xFF555555);
  static const textMuted = Color(0xFF616161);
  static const textFaint = Color(0xFF9E9E9E);
  static const textSoft = Color(0xFF757575);
  static const border = Color(0xFFE0E0E0);
  static const borderSoft = Color(0xFFF0F0F0);
  static const chevron = Color(0xFFBDBDBD);
  static const danger = Color(0xFFB00020);
  static const dangerSoft = Color(0xFFFDECEA);
  static const success = Color(0xFF2E7D32);
  static const importInk = Color(0xFF5D4037);
  static const highlight = Color(0xFFFFF3C4);
  static const swatchGreen = Color(0xFFC8E6C9);
  static const swatchBlue = Color(0xFFBBDEFB);
  static const swatchPink = Color(0xFFF8BBD0);

  static const darkBg = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E1E);
  static const darkBar = Color(0xFF0B1E45);
  static const darkBorder = Color(0xFF2C2C2C);
  static const darkText = Color(0xFFEDEDED);
  static const darkMuted = Color(0xFFBDBDBD);
  static const darkSelected = Color(0xFF1C3F6E);

  static const fontFamily = 'Inter';

  /// Font teks ayat. Mockup memakai Inter; ganti ke 'Lora' bila spec serif menang.
  static const verseFontFamily = fontFamily;

  // ── Radius ───────────────────────────────────────────────────────────────
  static const radius4 = 4.0;
  static const radius6 = 6.0;
  static const radius7 = 7.0;
  static const radiusSm = 8.0;
  static const radius10 = 10.0;
  static const radiusMd = 12.0;
  static const radius14 = 14.0;
  static const radius16 = 16.0;
  static const radiusLg = 24.0;

  // ── Jarak ────────────────────────────────────────────────────────────────
  static const space2 = 2.0;
  static const space4 = 4.0;
  static const space6 = 6.0;
  static const space8 = 8.0;
  static const space10 = 10.0;
  static const space12 = 12.0;
  static const space14 = 14.0;
  static const space16 = 16.0;
  static const space20 = 20.0;
  static const space24 = 24.0;
  static const space32 = 32.0;

  // ── Tinggi tetap ─────────────────────────────────────────────────────────
  static const navHeight = 80.0;
  static const appBarHeight = 56.0;
  static const toolbarHeight = 48.0;
  static const rowHeight = 44.0;
  static const buttonHeight = 48.0;
  static const sheetButton = 44.0;
  static const pillHeight = 27.0;
  static const gridCell = 34.0;
  static const searchHeight = 40.0;
  static const zoomRowHeight = 100.0;
  static const handleWidth = 40.0;
  static const handleHeight = 4.0;
  static const iconBadge = 36.0;

  // ── Ukuran font ──────────────────────────────────────────────────────────
  static const fs9 = 9.0;
  static const fs10 = 10.0;
  static const fs11 = 11.0;
  static const fs12 = 12.0;
  static const fs13 = 13.0;
  static const fs14 = 14.0;
  static const fs15 = 15.0;
  static const fs16 = 16.0;
  static const fs17 = 17.0;
  static const fs18 = 18.0;
  static const fs20 = 20.0;
  static const fs22 = 22.0;
  static const fs28 = 28.0;

  // ── Warna sadar tema ─────────────────────────────────────────────────────
  static bool isDark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  static Color bgOf(BuildContext c) => isDark(c) ? darkBg : bg;

  static Color surfaceOf(BuildContext c) => isDark(c) ? darkSurface : surface;

  static Color textOf(BuildContext c) => isDark(c) ? darkText : text;

  static Color mutedOf(BuildContext c) => isDark(c) ? darkMuted : textMuted;

  static Color faintOf(BuildContext c) => isDark(c) ? darkMuted : textFaint;

  static Color borderOf(BuildContext c) => isDark(c) ? darkBorder : border;

  /// Latar sorotan ayat: kuning terang di mode terang, amber solid di gelap.
  static Color highlightOf(BuildContext c) => isDark(c) ? accent : highlight;

  static Color highlightInkOf(BuildContext c) => isDark(c) ? darkBg : text;

  /// Latar ayat terpilih: biru muda di terang, navy gelap di gelap.
  static Color selectedBgOf(BuildContext c) =>
      isDark(c) ? darkSelected : primarySoft;

  /// Warna nomor ayat: navy di terang, amber di gelap.
  static Color verseNumberOf(BuildContext c) => isDark(c) ? accent : primary;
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
    onSurface: AppTokens.darkText,
    bar: AppTokens.darkBar,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color onSurface,
    required Color bar,
  }) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppTokens.primary,
          brightness: brightness,
        ).copyWith(
          primary: AppTokens.primary,
          secondary: AppTokens.accent,
          surface: surface,
          onSurface: onSurface,
          error: AppTokens.danger,
        );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTokens.fontFamily,
      scaffoldBackgroundColor: background,
      colorScheme: scheme,
      dividerColor: AppTokens.border,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: bar,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppTokens.appBarHeight,
        titleTextStyle: const TextStyle(
          fontFamily: AppTokens.fontFamily,
          fontSize: AppTokens.fs16,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      textTheme: Typography.material2021().black
          .apply(
            bodyColor: onSurface,
            displayColor: onSurface,
            fontFamily: AppTokens.fontFamily,
          )
          .copyWith(
            bodyMedium: TextStyle(
              fontFamily: AppTokens.fontFamily,
              fontSize: AppTokens.fs13,
              color: onSurface,
            ),
          ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTokens.primary,
      ),
    );
  }
}

/// Gaya teks yang nilainya diambil langsung dari mockup.
abstract final class AppText {
  static const appBar = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs16,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );

  static const breadcrumb = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs18,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );

  static const breadcrumbChip = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs11,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );

  static const pericope = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs17,
    fontWeight: FontWeight.bold,
    color: AppTokens.primary,
  );

  static const section = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs11,
    fontWeight: FontWeight.bold,
    color: AppTokens.textSoft,
  );

  static const sheetTitle = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs16,
    fontWeight: FontWeight.bold,
    color: AppTokens.primary,
  );

  static const sheetSub = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs11,
    color: AppTokens.textSoft,
  );

  static const verse = TextStyle(
    fontFamily: AppTokens.verseFontFamily,
    fontSize: AppTokens.fs16,
    height: 1.7,
    letterSpacing: 0,
  );

  static const verseNumber = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs11,
    fontWeight: FontWeight.bold,
    color: AppTokens.primary,
  );

  static const cardRef = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs13,
    fontWeight: FontWeight.bold,
    color: AppTokens.primary,
  );

  static const body13 = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs13,
  );

  static const body14 = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs14,
  );

  static const meta11 = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs11,
    color: AppTokens.textSoft,
  );

  static const meta10 = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs10,
    color: AppTokens.textSoft,
  );

  static const button = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs14,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );

  static const buttonSm = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs11,
    fontWeight: FontWeight.bold,
  );

  static const chip12 = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs12,
  );

  static const navLabel = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs11,
  );

  static const title28 = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs28,
    fontWeight: FontWeight.bold,
    color: AppTokens.primary,
  );

  static const onboardingSub = TextStyle(
    fontFamily: AppTokens.fontFamily,
    fontSize: AppTokens.fs16,
    color: AppTokens.textAlt,
  );
}
