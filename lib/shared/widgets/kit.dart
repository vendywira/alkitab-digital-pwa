import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// Tombol utama navy (mockup: 48/44 px, radius 12, label 14 bold putih).
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.height = AppTokens.buttonHeight,
    this.soft = false,
    this.icon,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final bool soft;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return SizedBox(
      height: height,
      child: TextButton(
        onPressed: enabled ? onPressed : null,
        style: TextButton.styleFrom(
          backgroundColor: soft
              ? (AppTokens.isDark(context)
                    ? AppTokens.darkSurface
                    : AppTokens.bg)
              : AppTokens.primary,
          foregroundColor: soft ? AppTokens.primary : Colors.white,
          disabledBackgroundColor: AppTokens.border,
          disabledForegroundColor: AppTokens.textFaint,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppTokens.space16),
          textStyle: AppText.button.copyWith(
            fontSize: soft ? AppTokens.fs13 : AppTokens.fs14,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: AppTokens.space8),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}

/// Kartu putih bergaris: dipakai koleksi, cari, setelan.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(
      AppTokens.space16,
      AppTokens.space12,
      AppTokens.space16,
      AppTokens.space12,
    ),
    this.radius = AppTokens.radiusMd,
    this.onTap,
    this.onLongPress,
    this.highlighted = false,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: highlighted ? AppTokens.primary : AppTokens.borderOf(context),
        ),
      ),
      child: child,
    );
    if (onTap == null && onLongPress == null) return card;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(radius),
      child: card,
    );
  }
}

/// Track abu radius 10, item terpilih putih radius 8 (mockup Mode Tabs).
class ModeTabs extends StatelessWidget {
  const ModeTabs({
    required this.labels,
    required this.index,
    required this.onChanged,
    super.key,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = AppTokens.isDark(context);
    // Penanda putih meluncur ke tab aktif, bukan melompat, supaya perpindahan
    // tab terasa halus.
    final alignment = labels.length <= 1
        ? Alignment.center
        : Alignment(-1 + 2 * index / (labels.length - 1), 0);
    return Container(
      height: 39,
      padding: const EdgeInsets.all(AppTokens.space4),
      decoration: BoxDecoration(
        color: dark ? AppTokens.darkSurface : AppTokens.track,
        borderRadius: BorderRadius.circular(AppTokens.radius10),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: alignment,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 1 / labels.length,
                heightFactor: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTokens.surfaceOf(context),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: dark ? 0.3 : 0.06,
                        ),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(i),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        style: AppText.chip12.copyWith(
                          color: i == index
                              ? AppTokens.primary
                              : AppTokens.textSoft,
                          fontWeight: i == index
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pil filter radius 16 tinggi 27 (mockup tag & chip ayat).
class FilterPill extends StatelessWidget {
  const FilterPill({
    required this.label,
    this.selected = false,
    this.onTap,
    this.bold = false,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final dark = AppTokens.isDark(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: AppTokens.pillHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppTokens.primary
              : (dark ? AppTokens.darkSurface : AppTokens.surface),
          borderRadius: BorderRadius.circular(AppTokens.radius16),
          border: Border.all(
            color: selected
                ? AppTokens.primary
                : (dark ? AppTokens.darkBorder : AppTokens.border),
          ),
        ),
        child: Text(
          label,
          style: AppText.meta11.copyWith(
            color: selected ? Colors.white : AppTokens.textSoft,
            fontWeight: selected || bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

/// Kotak pencarian 40 px radius 12 dengan ikon 16.
class SearchField extends StatelessWidget {
  const SearchField({
    required this.hint,
    this.controller,
    this.onChanged,
    this.autofocus = false,
    this.focusNode,
    this.trailing,
    this.height = AppTokens.searchHeight,
    super.key,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final FocusNode? focusNode;
  final Widget? trailing;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.space12),
      decoration: BoxDecoration(
        color: AppTokens.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: AppTokens.borderOf(context)),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 16, color: AppTokens.textFaint),
          const SizedBox(width: AppTokens.space8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              autofocus: autofocus,
              focusNode: focusNode,
              cursorColor: AppTokens.primary,
              style: AppText.body13.copyWith(color: AppTokens.textOf(context)),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: AppText.body13.copyWith(color: AppTokens.textFaint),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Kotak ikon 36×36 radius 8 latar biru muda.
class IconBadge extends StatelessWidget {
  const IconBadge({
    required this.icon,
    this.size = AppTokens.iconBadge,
    super.key,
  });

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTokens.primarySoft,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
      child: Icon(icon, size: 18, color: AppTokens.primary),
    );
  }
}

/// Chip tag ringkas yang bisa diketuk; lebar mengikuti teks.
class TagChip extends StatelessWidget {
  const TagChip({
    required this.label,
    this.onTap,
    this.selected = false,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: AppTokens.space6),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space8,
          vertical: AppTokens.space4,
        ),
        decoration: BoxDecoration(
          color: selected ? AppTokens.primary : AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radius6),
          border: Border.all(
            color: selected ? AppTokens.primary : AppTokens.borderOf(context),
          ),
        ),
        child: Text(
          label,
          style: AppText.meta11.copyWith(
            fontSize: AppTokens.fs10,
            color: selected ? Colors.white : AppTokens.textSoft,
          ),
        ),
      ),
    );
  }
}

/// Label tag kecil di dalam kartu (mockup `#penciptaan`).
class RefTag extends StatelessWidget {
  const RefTag({required this.label, this.muted = false, super.key});

  final String label;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final dark = AppTokens.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space6,
        vertical: AppTokens.space2,
      ),
      decoration: BoxDecoration(
        color: muted
            ? (dark ? AppTokens.darkSurface : AppTokens.bg)
            : AppTokens.primarySoft,
        borderRadius: BorderRadius.circular(AppTokens.radius6),
        border: muted ? Border.all(color: AppTokens.borderOf(context)) : null,
      ),
      child: Text(
        label,
        style: AppText.meta11.copyWith(
          color: muted ? AppTokens.textSoft : AppTokens.primary,
          fontSize: AppTokens.fs10,
        ),
      ),
    );
  }
}

/// Baris sheet bergaris (mockup: 44–62 px, ikon 18, label 13).
class SheetRow extends StatelessWidget {
  const SheetRow({
    required this.label,
    this.icon,
    this.sub,
    this.leading,
    this.trailing = true,
    this.onTap,
    this.height = AppTokens.rowHeight,
    super.key,
  });

  final String label;
  final IconData? icon;
  final String? sub;
  final Widget? leading;
  final bool trailing;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space16,
          vertical: AppTokens.space12,
        ),
        decoration: BoxDecoration(
          color: AppTokens.surfaceOf(context),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: AppTokens.borderOf(context)),
        ),
        child: Row(
          children: [
            if (leading != null)
              leading!
            else if (icon != null)
              Icon(icon, size: 20, color: AppTokens.primary),
            if (leading != null || icon != null)
              const SizedBox(width: AppTokens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: AppText.body13.copyWith(
                      color: AppTokens.textOf(context),
                    ),
                  ),
                  if (sub != null) ...[
                    const SizedBox(height: AppTokens.space2),
                    Text(sub!, style: AppText.meta11),
                  ],
                ],
              ),
            ),
            if (trailing)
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

/// Judul seksi kecil (mockup: "Ayat", "Catatan", "Bookmark").
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: AppText.section);
}
