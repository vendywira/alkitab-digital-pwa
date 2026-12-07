import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// 4 tab: Baca / Cari / Koleksi / Setelan. Tinggi 80, ikon 20, label 11.
class AppBottomNav extends StatefulWidget {
  const AppBottomNav({
    required this.currentIndex,
    required this.onTap,
    this.onSwipe,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Geser horizontal di tab bar: `-1` tab kiri, `+1` tab kanan.
  final ValueChanged<int>? onSwipe;

  static const items = [
    (icon: Icons.menu_book_outlined, active: Icons.menu_book, label: 'Baca'),
    (icon: Icons.search, active: Icons.search, label: 'Cari'),
    (icon: Icons.bookmark_border, active: Icons.bookmark, label: 'Koleksi'),
    (icon: Icons.settings_outlined, active: Icons.settings, label: 'Setelan'),
  ];

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav> {
  /// Jarak geser terkumpul selama satu tarikan di tab bar.
  double _dragDx = 0;

  void _onDragStart(DragStartDetails _) => _dragDx = 0;

  void _onDragUpdate(DragUpdateDetails d) => _dragDx += d.delta.dx;

  void _onDragEnd(DragEndDetails d) {
    final swept = _dragDx;
    final velocity = d.velocity.pixelsPerSecond.dx;
    _dragDx = 0;
    // Geseran pendek tetap dihitung bila tarikannya cepat (flick).
    final distance = swept.abs() >= 24
        ? swept
        : (velocity.abs() >= 300 ? velocity : 0.0);
    if (distance == 0) return;
    widget.onSwipe?.call(distance < 0 ? 1 : -1);
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTokens.isDark(context);
    final fg = dark ? AppTokens.darkMuted : AppTokens.textMuted;
    final swipe = widget.onSwipe;
    return Container(
      height: AppTokens.navHeight + MediaQuery.of(context).padding.bottom,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        border: Border(top: BorderSide(color: AppTokens.borderOf(context))),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: swipe == null ? null : _onDragStart,
        onHorizontalDragUpdate: swipe == null ? null : _onDragUpdate,
        onHorizontalDragEnd: swipe == null ? null : _onDragEnd,
        child: Row(
          children: [
            for (var i = 0; i < AppBottomNav.items.length; i++)
              Expanded(
                child: GestureDetector(
                  onTap: () => widget.onTap(i),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        i == widget.currentIndex
                            ? AppBottomNav.items[i].active
                            : AppBottomNav.items[i].icon,
                        size: 20,
                        color: i == widget.currentIndex
                            ? AppTokens.primary
                            : fg,
                      ),
                      const SizedBox(height: AppTokens.space4),
                      Text(
                        AppBottomNav.items[i].label,
                        style: AppText.navLabel.copyWith(
                          color: i == widget.currentIndex
                              ? AppTokens.primary
                              : fg,
                          fontWeight: i == widget.currentIndex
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
      ),
    );
  }
}
