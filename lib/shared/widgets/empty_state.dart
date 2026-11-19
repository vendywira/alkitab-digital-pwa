import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

/// Keadaan kosong: ikon 40, judul 15 bold navy, pesan 11.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.space24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Icon(icon, size: 26, color: AppTokens.primary),
            ),
            const SizedBox(height: AppTokens.space12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.pericope.copyWith(fontSize: AppTokens.fs15),
            ),
            if (message != null) ...[
              const SizedBox(height: AppTokens.space6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: AppText.meta11.copyWith(height: 1.5),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppTokens.space16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
