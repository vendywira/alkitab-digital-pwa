import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// Bottom sheet standar mockup: radius 24 atas, handle 40×4, judul 16 bold,
/// tombol tutup `×`, padding 16, jarak antar blok 12.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required Widget child,
  String? title,
  String? subtitle,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: AppTokens.surfaceOf(context),
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.radiusLg),
      ),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space8,
          AppTokens.space16,
          AppTokens.space24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: AppTokens.handleWidth,
                height: AppTokens.handleHeight,
                decoration: BoxDecoration(
                  color: AppTokens.borderOf(sheetContext),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (title != null) ...[
              const SizedBox(height: AppTokens.space12),
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: AppText.sheetTitle),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(sheetContext).pop(),
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      '×',
                      style: TextStyle(
                        fontFamily: AppTokens.fontFamily,
                        fontSize: AppTokens.fs22,
                        height: 1.2,
                        color: AppTokens.textSoft,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (subtitle != null) ...[
              const SizedBox(height: AppTokens.space4),
              Text(subtitle, style: AppText.sheetSub),
            ],
            const SizedBox(height: AppTokens.space12),
            Flexible(child: child),
          ],
        ),
      ),
    ),
  );
}

/// Baris kanal bagikan / tujuan ekspor: ikon 20, label, chevron.
class SheetAction extends StatelessWidget {
  const SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
        decoration: BoxDecoration(
          color: AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: AppTokens.borderOf(context)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppTokens.primary),
            const SizedBox(width: AppTokens.space12),
            Expanded(
              child: Text(
                label,
                style: AppText.body14.copyWith(
                  color: AppTokens.textOf(context),
                ),
              ),
            ),
            trailing ??
                const Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: AppTokens.chevron,
                ),
          ],
        ),
      ),
    );
  }
}
