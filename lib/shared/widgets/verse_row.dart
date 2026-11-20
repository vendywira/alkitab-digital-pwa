import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// Satu baris ayat: nomor kecil 11 bold navy, teks 15/150%.
/// Latar putih, atau kuning bila disorot (amber di mode gelap).
class VerseRow extends StatelessWidget {
  const VerseRow({
    required this.number,
    required this.text,
    this.highlighted = false,
    this.highlightColor,
    this.selected = false,
    this.textScale = 1.0,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final int number;
  final String text;
  final bool highlighted;
  final Color? highlightColor;
  final bool selected;

  /// Faktor zoom teks ayat (1.0 = 100%).
  final double textScale;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final bg = highlighted
        ? (AppTokens.isDark(context)
              ? AppTokens.accent
              : (highlightColor ?? AppTokens.highlight))
        : selected
        ? AppTokens.primarySoft
        : AppTokens.surfaceOf(context);
    final ink = highlighted
        ? AppTokens.highlightInkOf(context)
        : AppTokens.textOf(context);
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: Container(
        color: bg,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space16,
          vertical: AppTokens.space4,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('$number', style: AppText.verseNumber),
            ),
            const SizedBox(width: AppTokens.space6),
            Expanded(
              child: Text(
                text,
                style: AppText.verse.copyWith(
                  fontSize: AppTokens.fs16 * textScale,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
