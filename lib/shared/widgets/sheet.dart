import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// Bottom sheet standar mockup: radius 24 atas, handle 40×4, padding 16.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required Widget child,
  String? title,
  bool isScrollControlled = false,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: dark ? AppTokens.darkSurface : AppTokens.surface,
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.radiusLg)),
    ),
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space8,
          AppTokens.space16,
          AppTokens.space16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTokens.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            if (title != null) ...[
              Text(title, style: AppText.sheetTitle),
              const SizedBox(height: AppTokens.space12),
            ],
            Flexible(child: child),
          ],
        ),
      ),
    ),
  );
}

/// Baris aksi sheet (ikon + label), dipakai di Aksi Ayat/Bagikan.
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.space12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppTokens.primary),
            const SizedBox(width: AppTokens.space12),
            Expanded(child: Text(label, style: AppText.body)),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
