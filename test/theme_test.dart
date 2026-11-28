import 'dart:math' as math;

import 'package:alkitab_pwa/app/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('light theme memakai token mockup', () {
    final t = AppTheme.light();
    expect(t.scaffoldBackgroundColor, const Color(0xFFF5F5F5));
    expect(t.colorScheme.primary, const Color(0xFF0D47A1));
    expect(t.textTheme.bodyMedium?.fontFamily, 'Inter');
    expect(t.appBarTheme.backgroundColor, const Color(0xFF0D47A1));
    expect(AppTokens.verseFontFamily, 'Inter');
  });

  test('dark theme memakai token gelap', () {
    final t = AppTheme.dark();
    expect(t.scaffoldBackgroundColor, const Color(0xFF121212));
    expect(t.appBarTheme.backgroundColor, const Color(0xFF0B1E45));
  });

  test('ayat tersorot & terpilih terbaca di mode gelap', () {
    // WCAG AA teks normal = 4.5:1.
    expect(_contrast(AppTokens.darkBg, AppTokens.accent), greaterThan(4.5));
    expect(
      _contrast(AppTokens.darkSelected, AppTokens.darkText),
      greaterThan(4.5),
    );
    expect(
      _contrast(AppTokens.darkSelected, AppTokens.accent),
      greaterThan(4.5),
    );
  });
}

double _luminance(Color c) {
  double lin(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
