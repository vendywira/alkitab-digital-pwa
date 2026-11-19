import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';

import '../../app/scope.dart';
import '../../app/theme/tokens.dart';
import '../../shared/widgets/sheet.dart';

/// Sheet video catatan: poster + pemutar Blob URL (web) atau pesan fallback.
Future<void> showVideoSheet(BuildContext context, {String storageKey = 'demo-poster'}) {
  final store = AppScope.of(context).video;
  return showAppSheet<void>(
    context,
    title: 'Video Catatan',
    child: Observer(
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: AppTokens.darkBar,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            child: Center(
              child: IconButton.filled(
                iconSize: 34,
                style: IconButton.styleFrom(
                  backgroundColor: AppTokens.accent,
                  foregroundColor: AppTokens.text,
                ),
                icon: const Icon(Icons.play_arrow),
                onPressed: () async {
                  final url = await AppScope.of(context)
                      .storage
                      .getMediaUrl(storageKey, mime: 'video/mp4');
                  if (url.isEmpty) {
                    await store.open('');
                    return;
                  }
                  await store.open(url);
                },
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space8),
          Text(
            store.error ?? 'Video demo 0:24 · disimpan offline',
            style: AppText.meta,
          ),
        ],
      ),
    ),
  );
}
