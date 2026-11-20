import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// 4 tab: Baca / Cari / Koleksi / Setelan. Tinggi 80, ikon 20, label 11.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const items = [
    (icon: Icons.menu_book_outlined, active: Icons.menu_book, label: 'Baca'),
    (icon: Icons.search, active: Icons.search, label: 'Cari'),
    (icon: Icons.bookmark_border, active: Icons.bookmark, label: 'Koleksi'),
    (icon: Icons.settings_outlined, active: Icons.settings, label: 'Setelan'),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = AppTokens.isDark(context);
    final fg = dark ? AppTokens.darkMuted : AppTokens.textMuted;
    return Container(
      height: AppTokens.navHeight + MediaQuery.of(context).padding.bottom,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        border: Border(top: BorderSide(color: AppTokens.borderOf(context))),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onTap(i),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      i == currentIndex ? items[i].active : items[i].icon,
                      size: 20,
                      color: i == currentIndex ? AppTokens.primary : fg,
                    ),
                    const SizedBox(height: AppTokens.space4),
                    Text(
                      items[i].label,
                      style: AppText.navLabel.copyWith(
                        color: i == currentIndex ? AppTokens.primary : fg,
                        fontWeight: i == currentIndex
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
