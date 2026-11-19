import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet video catatan: poster 16:9 + pemutar Blob URL (web) atau fallback.
Future<void> showVideoSheet(
  BuildContext context, {
  String storageKey = 'demo-poster',
}) {
  final store = AppScope.of(context).video;
  return showAppSheet<void>(
    context,
    title: 'Video Catatan',
    child: Observer(
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: AppTokens.textMuted,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            child: Stack(
              children: [
                Center(
                  child: GestureDetector(
                    onTap: () async {
                      final url = await AppScope.of(context)
                          .storage
                          .getMediaUrl(storageKey, mime: 'video/mp4');
                      if (url.isEmpty) {
                        await store.open('');
                        return;
                      }
                      await store.open(url);
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.72),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow,
                        size: 32,
                        color: AppTokens.primary,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: AppTokens.space10,
                  top: AppTokens.space10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space6,
                      vertical: AppTokens.space2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTokens.surface,
                      borderRadius: BorderRadius.circular(AppTokens.radius6),
                    ),
                    child: Text(
                      'VIDEO',
                      style: AppText.meta10.copyWith(
                        fontSize: AppTokens.fs9,
                        fontWeight: FontWeight.bold,
                        color: AppTokens.primary,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: AppTokens.space12,
                  bottom: AppTokens.space10,
                  child: Text(
                    '1:12',
                    style: AppText.meta10.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space8),
          Text(
            store.error ?? 'Video demo 1:12 · disimpan offline',
            style: AppText.meta11,
          ),
        ],
      ),
    ),
  );
}
