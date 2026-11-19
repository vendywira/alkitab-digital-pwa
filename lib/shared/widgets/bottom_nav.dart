import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// 4 tab: Baca / Cari / Koleksi / Setelan. Tinggi 80, label 11px.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({required this.currentIndex, required this.onTap, super.key});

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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? AppTokens.darkSurface : AppTokens.surface;
    return Container(
      height: AppTokens.navHeight + MediaQuery.of(context).padding.bottom,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTokens.border)),
      ),
      child: Material(
        color: bg,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        i == currentIndex ? items[i].active : items[i].icon,
                        size: 22,
                        color: i == currentIndex
                            ? AppTokens.primary
                            : AppTokens.textFaint,
                      ),
                      const SizedBox(height: AppTokens.space4),
                      Text(
                        items[i].label,
                        style: TextStyle(
                          fontFamily: AppTokens.fontFamily,
                          fontSize: AppTokens.fsMeta,
                          color: i == currentIndex
                              ? AppTokens.primary
                              : AppTokens.textFaint,
                          fontWeight: i == currentIndex
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
