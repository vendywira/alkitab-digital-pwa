import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// Chip "Aa 100%" melayang di atas daftar ayat; ketuk untuk mengganti ukuran
/// teks. Dipakai layar Baca dan Tafsiran.
class ZoomChip extends StatelessWidget {
  const ZoomChip({required this.percent, required this.onTap, super.key});

  final int percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('reader-zoom'),
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
        decoration: BoxDecoration(
          color: AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radius16),
          border: Border.all(color: AppTokens.borderOf(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Aa',
              style: TextStyle(
                fontFamily: AppTokens.fontFamily,
                fontSize: AppTokens.fs13,
                fontWeight: FontWeight.bold,
                color: AppTokens.primary,
              ),
            ),
            const SizedBox(width: AppTokens.space4),
            Text('$percent%', style: AppText.meta11),
          ],
        ),
      ),
    );
  }
}
