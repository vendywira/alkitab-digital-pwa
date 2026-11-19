import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

class TagChip extends StatelessWidget {
  const TagChip({
    required this.label,
    this.selected = false,
    this.onTap,
    this.onRemove,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space12,
          vertical: AppTokens.space6,
        ),
        decoration: BoxDecoration(
          color: selected ? AppTokens.primary : AppTokens.primarySoft,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppText.meta.copyWith(
                fontSize: 12,
                color: selected ? Colors.white : AppTokens.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (onRemove != null) ...[
              const SizedBox(width: AppTokens.space4),
              InkWell(
                onTap: onRemove,
                child: Icon(
                  Icons.close,
                  size: 14,
                  color: selected ? Colors.white : AppTokens.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
