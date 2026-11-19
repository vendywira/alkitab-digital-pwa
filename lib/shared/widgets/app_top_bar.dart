import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// App bar navy dengan judul tengah dan slot kanan (mockup: chip TB, ikon cari).
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    required this.title,
    this.actions = const [],
    this.onBack,
    this.showBack = false,
    super.key,
  });

  final String title;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(AppTokens.appBarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      leading: showBack
          ? IconButton(
              icon: const Icon(Icons.arrow_back, size: 22),
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            )
          : null,
      title: Text(title),
      centerTitle: true,
      actions: [...actions, const SizedBox(width: AppTokens.space8)],
    );
  }
}
