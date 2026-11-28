import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// App bar navy 56 px: judul 16 bold kiri, aksi kanan, opsional `‹` kembali.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    this.title = '',
    this.actions = const [],
    this.leading,
    this.showBack = false,
    this.onBack,
    super.key,
  });

  final String title;
  final List<Widget> actions;
  final Widget? leading;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(AppTokens.appBarHeight);

  @override
  Widget build(BuildContext context) {
    final bar = AppTokens.isDark(context)
        ? AppTokens.darkBar
        : AppTokens.primary;
    return Container(
      height: AppTokens.appBarHeight,
      color: bar,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
      child: Row(
        children: [
          if (leading != null)
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: leading!),
            )
          else if (showBack)
            GestureDetector(
              onTap: onBack ?? () => Navigator.of(context).maybePop(),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.only(right: AppTokens.space8),
                child: Text(
                  '‹',
                  style: TextStyle(
                    fontFamily: AppTokens.fontFamily,
                    fontSize: AppTokens.fs22,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          if (title.isNotEmpty)
            Expanded(child: Text(title, style: AppText.appBar))
          else if (leading == null)
            const Spacer(),
          ...actions,
        ],
      ),
    );
  }
}
