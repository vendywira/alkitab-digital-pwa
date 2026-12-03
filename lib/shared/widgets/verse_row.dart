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
    this.bookmarked = false,
    this.selected = false,
    this.active = false,
    this.textScale = 1.0,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final int number;
  final String text;
  final bool highlighted;
  final Color? highlightColor;

  /// Penanda bookmark kecil di kanan ayat (hanya di ayat pertama rentang).
  final bool bookmarked;
  final bool selected;

  /// Ayat yang sedang dibacakan audio.
  final bool active;

  /// Faktor zoom teks ayat (1.0 = 100%).
  final double textScale;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final dark = AppTokens.isDark(context);
    final bg = active
        ? AppTokens.selectedBgOf(context)
        : highlighted
        ? (dark ? AppTokens.accent : (highlightColor ?? AppTokens.highlight))
        : selected
        ? AppTokens.selectedBgOf(context)
        : AppTokens.surfaceOf(context);
    final ink = highlighted
        ? AppTokens.highlightInkOf(context)
        : AppTokens.textOf(context);
    // Nomor ikut tinta sorotan di gelap; navy di atas amber tak terbaca.
    final numberInk = highlighted && dark
        ? AppTokens.highlightInkOf(context)
        : AppTokens.verseNumberOf(context);
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: active
              ? const Border(
                  left: BorderSide(color: AppTokens.primary, width: 3),
                )
              : null,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space16,
          vertical: AppTokens.space4,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '$number',
                style: AppText.verseNumber.copyWith(color: numberInk),
              ),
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
            if (bookmarked)
              Padding(
                padding: const EdgeInsets.only(
                  left: AppTokens.space6,
                  top: AppTokens.space2,
                ),
                child: Icon(
                  Icons.bookmark,
                  size: 13,
                  color: dark
                      ? (highlighted
                            ? AppTokens.highlightInkOf(context)
                            : AppTokens.accent)
                      : AppTokens.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
