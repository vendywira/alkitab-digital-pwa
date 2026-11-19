import 'package:alkitab_pwa/app/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('light theme memakai token mockup', () {
    final t = AppTheme.light();
    expect(t.scaffoldBackgroundColor, const Color(0xFFF5F5F5));
    expect(t.colorScheme.primary, const Color(0xFF1A237E));
    expect(t.textTheme.bodyMedium?.fontFamily, 'Inter');
    expect(t.appBarTheme.backgroundColor, const Color(0xFF1A237E));
    expect(AppTokens.verseFontFamily, 'Inter');
  });

  test('dark theme memakai token gelap', () {
    final t = AppTheme.dark();
    expect(t.scaffoldBackgroundColor, const Color(0xFF121212));
    expect(t.appBarTheme.backgroundColor, const Color(0xFF0D1030));
  });
}
