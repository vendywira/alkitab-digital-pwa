import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// Satu baris ayat: nomor kecil di kiri, teks 15px/150%, sorotan = latar kuning.
class VerseRow extends StatelessWidget {
  const VerseRow({
    required this.number,
    required this.text,
    this.highlighted = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final int number;
  final String text;
  final bool highlighted;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = highlighted
        ? (dark ? AppTokens.accent.withValues(alpha: 0.2) : AppTokens.highlight)
        : Colors.transparent;
    final fg = dark ? const Color(0xFFEDEDED) : AppTokens.text;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space6,
          vertical: AppTokens.space4,
        ),
        decoration: BoxDecoration(
          color: selected ? AppTokens.primarySoft : bg,
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              child: Text(
                '$number',
                style: AppText.meta.copyWith(
                  color: AppTokens.textFaint,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text(
                text,
                style: AppText.verse.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
