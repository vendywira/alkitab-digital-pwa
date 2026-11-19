import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';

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
            Icon(icon, size: 40, color: AppTokens.textFaint),
            const SizedBox(height: AppTokens.space12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.pericope.copyWith(fontSize: 15),
            ),
            if (message != null) ...[
              const SizedBox(height: AppTokens.space6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: AppText.meta,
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
